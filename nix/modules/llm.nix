_: {
  flake.nixosModules.llm =
    { pkgs, lib, ... }:
    let
      # On RDNA4, ROCm beats Vulkan at prompt processing and generation for
      # both dense and MoE models.
      llama-cpp = pkgs.llama-cpp-rocm;

      # Weights live outside the store: llama-models downloads them here once,
      # and llama-swap loads them from disk without touching the network.
      modelDir = "/var/lib/llama-models";

      # Every served model, pinned to a Hugging Face commit. Each file is
      # checked against the SHA-256 Hugging Face publishes for it. A model with
      # an mmproj also gets that vision projector, from the same commit.
      models = {
        "flint-1.1" = {
          repo = "unsloth/flint-v1.1-GGUF";
          rev = "3a53d35c54c9cc25c24d535df4d262e10ab04b33";
          file = "flint-v1.1-UD-Q3_K_XL.gguf";
          sha256 = "33a03fc567d6eacfa94445c7f2b6cdd6f08c982e5a653b494b9f72b0647381a3";
        };
        "gemma-4-26b-a4b-vision" = {
          repo = "HauhauCS/Gemma4-26B-A4B-QAT-Uncensored-HauhauCS-Balanced-MTP";
          rev = "f9093662a2e7ae0503f637088bc96f77a1a70c83";
          file = "Gemma4-26B-A4B-QAT-Uncensored-HauhauCS-Balanced-Q4_K_M.gguf";
          sha256 = "3c13133469e431312fffb8b1d9c85ae42199e6bb5746ea1da84e8ddf2097d73c";
          mmproj = {
            file = "mmproj-Gemma4-26B-A4B-QAT-Uncensored-HauhauCS-Balanced-BF16.gguf";
            sha256 = "b5346e5bfd906f5e16878c2d0b8243e948ca7410fa28ea35be9b0c54a0ac10b7";
          };
        };
        "qwen4-35b-a3b" = {
          repo = "bartowski/Qwen4-35B-A3B-GGUF";
          rev = "beca70cfdea28322e3ed11e224848936fb0ccfc6";
          file = "Qwen4-35B-A3B-Q3_K_M.gguf";
          sha256 = "e36621e05ecf7f35b40ed0b774fed9a0875f7862956842c3b3cb22fe2899b713";
        };
        "qwen3-0.6b-embedding" = {
          repo = "Qwen/Qwen3-Embedding-0.6B-GGUF";
          rev = "370f27d7550e0def9b39c1f16d3fbaa13aa67728";
          file = "Qwen3-Embedding-0.6B-Q8_0.gguf";
          sha256 = "06507c7b42688469c4e7298b0a1e16deff06caf291cf0a5b278c308249c3e439";
        };
        "qwen3-4b-instruct" = {
          repo = "unsloth/Qwen3-4B-Instruct-2507-GGUF";
          rev = "a06e946bb6b655725eafa393f4a9745d460374c9";
          file = "Qwen3-4B-Instruct-2507-Q4_K_M.gguf";
          sha256 = "3605803b982cb64aead44f6c1b2ae36e3acdb41d8e46c8a94c6533bc4c67e597";
        };
        "devstral-small-2-24b" = {
          repo = "bartowski/mistralai_Devstral-Small-2-24B-Instruct-2512-GGUF";
          rev = "027695770ae1de77c2f6fb19f8e1ba9d65fcd15d";
          file = "mistralai_Devstral-Small-2-24B-Instruct-2512-IQ4_XS.gguf";
          sha256 = "5c6b371fb28e229985294b68cd7d9d2ab926790b9c12960160370f54602fad72";
        };
      };

      # On disk, a model's weights are <name>.gguf and its vision projector
      # <name>.mmproj.gguf.
      weights = name: "${modelDir}/${name}.gguf";
      projector = name: "${modelDir}/${name}.mmproj.gguf";

      downloads = lib.concatLists (
        lib.mapAttrsToList (
          name: model:
          [
            {
              path = weights name;
              inherit (model)
                repo
                rev
                file
                sha256
                ;
            }
          ]
          ++ lib.optional (model ? mmproj) {
            path = projector name;
            inherit (model) repo rev;
            inherit (model.mmproj) file sha256;
          }
        ) models
      );

      fetchModels = pkgs.writeShellApplication {
        name = "fetch-llama-models";
        runtimeInputs = [
          pkgs.coreutils
          pkgs.curl
          pkgs.findutils
        ];
        text = ''
          ${lib.concatMapStrings (download: ''
            if [ ! -f ${download.path} ]; then
              part=${download.path}.part
              curl --fail --location --retry 10 --continue-at - --output "$part" \
                https://huggingface.co/${download.repo}/resolve/${download.rev}/${download.file}
              if ! echo "${download.sha256}  $part" | sha256sum --check --status; then
                rm -f "$part"
                echo "${download.path}: checksum mismatch" >&2
                exit 1
              fi
              mv "$part" ${download.path}
            fi
          '') downloads}
          # Drop GGUFs that are no longer listed, and llama.cpp's own Hugging
          # Face cache from before models were pinned.
          find ${modelDir} -maxdepth 1 -name '*.gguf' ${
            lib.concatMapStrings (download: "! -name ${baseNameOf download.path} ") downloads
          }-delete
          rm -rf /var/cache/llama-swap/huggingface
        '';
      };

      serve =
        name: flags:
        lib.concatStringsSep " " (
          [
            (lib.getExe' llama-cpp "llama-server")
            "--port \${PORT}"
            "--model ${weights name}"
          ]
          ++ lib.optional (models.${name} ? mmproj) "--mmproj ${projector name}"
          ++ [
            "--n-gpu-layers 99"
            "--flash-attn on"
            "--jinja"
            # opencode sends no output limit, so a model stuck in a loop would
            # otherwise generate until the context is full.
            "--n-predict 16384"
          ]
          ++ flags
        );
    in
    {
      # llama-bench and llama-cli, for tuning flags against the card.
      environment.systemPackages = [ llama-cpp ];

      services.llama-swap = {
        enable = true;
        settings = {
          # Loading a model from the SATA SSD takes up to a minute.
          healthCheckTimeout = 300;
          models = {
            # Agentic coding. An MoE trained for coding agents; 18.5 GB at
            # Q3_K_XL, so 20 layers of experts stay in system RAM. Samplers
            # are the model card's.
            "flint-1.1" = {
              cmd = serve "flint-1.1" [
                "--ctx-size 65536"
                "--parallel 1"
                "--n-cpu-moe 20"
                "--ubatch-size 1024"
                "--batch-size 2048"
                "--cache-type-k q8_0"
                "--cache-type-v q8_0"
                "--temp 1.0"
                "--top-p 0.95"
                "--top-k 20"
              ];
              ttl = 900;
            };
            # The craft apps: sees their previews and screenshots. 16.8 GB at
            # Q4_K_M plus a 1.2 GB vision projector, so 12 layers of experts
            # stay in system RAM. Models that take images end in -vision.
            "gemma-4-26b-a4b-vision" = {
              cmd = serve "gemma-4-26b-a4b-vision" [
                "--ctx-size 65536"
                "--parallel 1"
                "--n-cpu-moe 12"
                "--cache-type-k q8_0"
                "--cache-type-v q8_0"
              ];
              ttl = 900;
            };
            # PentAGI. An agentic MoE; 29.7 GB at Q3_K_M, of which 11.5 GB is
            # n-gram embeddings that stay in system RAM, as do 18 layers of
            # experts. Samplers are the model card's thinking mode.
            "qwen4-35b-a3b" = {
              cmd = serve "qwen4-35b-a3b" [
                "--ctx-size 65536"
                # Two 32k slots out of the 64k cache, so PentAGI's interleaved
                # agents each keep a warm prefix instead of re-reading their
                # whole prompt every turn. cache-reuse shifts partial matches.
                "--parallel 2"
                "--cache-reuse 256"
                "--n-cpu-moe 18"
                "--cache-type-k q8_0"
                "--cache-type-v q8_0"
                "--temp 1.0"
                "--top-p 0.95"
                "--top-k 20"
                "--min-p 0.0"
              ];
              ttl = 900;
              # PentAGI sends dozens of requests at once. Above the limit
              # llama-swap answers 429 instead of queueing (default 10).
              concurrencyLimit = 100;
            };
            # Embeddings for PentAGI's memory. 0.6 GB, on the CPU so the
            # chat models keep the card. Models that only embed end in
            # -embedding.
            "qwen3-0.6b-embedding" = {
              cmd = lib.concatStringsSep " " [
                (lib.getExe' llama-cpp "llama-server")
                "--port \${PORT}"
                "--model ${weights "qwen3-0.6b-embedding"}"
                "--embedding"
                "--pooling last"
                "--device none"
                "--n-gpu-layers 0"
                "--ctx-size 8192"
                "--batch-size 8192"
                "--ubatch-size 8192"
              ];
            };
            # PentAGI's trivial agents (memory lookup, short summaries). A small
            # dense model on the CPU, so it takes that work off Qwen4 without
            # touching the card. Non-thinking Instruct; samplers are the model
            # card's. groups.pentagi-cpu keeps it loaded beside Qwen4.
            "qwen3-4b-instruct" = {
              cmd = lib.concatStringsSep " " [
                (lib.getExe' llama-cpp "llama-server")
                "--port \${PORT}"
                "--model ${weights "qwen3-4b-instruct"}"
                "--device none"
                "--n-gpu-layers 0"
                "--jinja"
                "--ctx-size 32768"
                "--parallel 1"
                "--n-predict 16384"
                "--temp 0.7"
                "--top-p 0.8"
                "--top-k 20"
                "--min-p 0.0"
                "--presence-penalty 1.5"
              ];
              # PentAGI bursts requests; queue past the limit instead of 429.
              concurrencyLimit = 100;
            };
            # An A/B against Qwen4 for PentAGI. A dense 24B that fits the card
            # whole at IQ4_XS (12.8 GB), so nothing spills to system RAM the way
            # Qwen4's experts do. A dense model's KV cache is too big for 64k on
            # this card, so one 32k slot rather than Qwen4's two. Temperature is
            # the model card's for agentic use.
            "devstral-small-2-24b" = {
              cmd = serve "devstral-small-2-24b" [
                "--ctx-size 32768"
                "--parallel 1"
                "--cache-reuse 256"
                "--cache-type-k q8_0"
                "--cache-type-v q8_0"
                "--temp 0.15"
              ];
              ttl = 900;
              # PentAGI bursts requests; queue past the limit instead of 429.
              concurrencyLimit = 100;
            };
          };
          # Loading a chat model never unloads the embedding model.
          groups.embeddings = {
            swap = false;
            exclusive = false;
            persistent = true;
            members = [ "qwen3-0.6b-embedding" ];
          };
          # Qwen4 keeps the card; this small model stays loaded on the CPU
          # beside it, so trivial-agent calls never evict Qwen4.
          groups.pentagi-cpu = {
            swap = false;
            exclusive = false;
            persistent = true;
            members = [ "qwen3-4b-instruct" ];
          };
        };
      };

      # Downloads run here rather than on a model's first request, and a deploy
      # doesn't wait on them (Type=exec). A model whose file isn't down yet
      # fails to load until it is.
      systemd.services.llama-models = {
        description = "Download the GGUF files llama-swap serves";
        wantedBy = [ "multi-user.target" ];
        wants = [ "network-online.target" ];
        after = [ "network-online.target" ];
        serviceConfig = {
          Type = "exec";
          RemainAfterExit = true;
          ExecStart = lib.getExe fetchModels;
          Restart = "on-failure";
          RestartSec = 60;
          # llama-swap's dynamic user, so both units share the model directory
          # and this one can empty llama.cpp's old cache.
          DynamicUser = true;
          User = "llama-swap";
          StateDirectory = "llama-models";
          CacheDirectory = "llama-swap";
        };
      };

      systemd.services.llama-swap = {
        serviceConfig = {
          User = "llama-swap";
          StateDirectory = "llama-models";
        };
        # The Radeon 610M iGPU enumerates as ROCm device 1; keep llama.cpp on
        # the RX 9070 XT.
        environment.HIP_VISIBLE_DEVICES = "0";
      };
    };
}
