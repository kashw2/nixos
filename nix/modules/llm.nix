{ ... }:
{
  flake.nixosModules.llm =
    { pkgs, lib, ... }:
    let
      # On RDNA4, ROCm beats Vulkan at prompt processing and generation for
      # both dense and MoE models.
      llama-cpp = pkgs.llama-cpp-rocm;

      # Weights live outside the store: llama-models downloads them here once,
      # and llama-swap loads them from disk without touching the network.
      modelDir = "/var/lib/llama-models";
      gguf = name: "${modelDir}/${name}.gguf";

      # Every GGUF that is served, pinned to a Hugging Face commit and checked
      # against the SHA-256 Hugging Face publishes for it. The attribute name
      # is the file name on disk.
      ggufs = {
        "qwen3.6-35b-a3b" = {
          repo = "mradermacher/Qwen3.6-35B-A3B-uncensored-heretic-i1-GGUF";
          rev = "97c91a931dbfd582487e8866bd129a2e8765051d";
          file = "Qwen3.6-35B-A3B-uncensored-heretic.i1-Q4_K_M.gguf";
          sha256 = "d84e4fca46fcaa136c0ad5a815aa72418ad0b7a4495ad9023255ebb3d5f4a851";
        };
        "qwen3.6-35b-a3b-fast" = {
          repo = "mradermacher/Qwen3.6-35B-A3B-uncensored-heretic-i1-GGUF";
          rev = "97c91a931dbfd582487e8866bd129a2e8765051d";
          file = "Qwen3.6-35B-A3B-uncensored-heretic.i1-IQ3_XXS.gguf";
          sha256 = "c00851e64e1f69554d6bad0f4d7b8a2b851bc7a9d1e78cf37800d17d4d5d9459";
        };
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
        };
        "gemma-4-26b-a4b-vision-mmproj" = {
          repo = "HauhauCS/Gemma4-26B-A4B-QAT-Uncensored-HauhauCS-Balanced-MTP";
          rev = "f9093662a2e7ae0503f637088bc96f77a1a70c83";
          file = "mmproj-Gemma4-26B-A4B-QAT-Uncensored-HauhauCS-Balanced-BF16.gguf";
          sha256 = "b5346e5bfd906f5e16878c2d0b8243e948ca7410fa28ea35be9b0c54a0ac10b7";
        };
      };

      # Where llama.cpp's own Hugging Face cache kept files before they were
      # pinned. Its blobs are named by SHA-256, so matching files are moved
      # over instead of downloaded again.
      oldCache = "/var/cache/llama-swap/huggingface";

      fetchModels = pkgs.writeShellApplication {
        name = "fetch-llama-models";
        runtimeInputs = [
          pkgs.coreutils
          pkgs.curl
          pkgs.findutils
        ];
        text = ''
          ${lib.concatStrings (
            lib.mapAttrsToList (name: model: ''
              if [ ! -f ${gguf name} ]; then
                part=${gguf name}.part
                blob=${oldCache}/hub/models--${
                  lib.replaceStrings [ "/" ] [ "--" ] model.repo
                }/blobs/${model.sha256}
                if [ -f "$blob" ]; then
                  mv "$blob" "$part"
                else
                  curl --fail --location --retry 10 --continue-at - --output "$part" \
                    https://huggingface.co/${model.repo}/resolve/${model.rev}/${model.file}
                fi
                if ! echo "${model.sha256}  $part" | sha256sum --check --status; then
                  rm -f "$part"
                  echo "${name}: checksum mismatch" >&2
                  exit 1
                fi
                mv "$part" ${gguf name}
              fi
            '') ggufs
          )}
          # Drop GGUFs that are no longer listed, and the old cache.
          find ${modelDir} -maxdepth 1 -name '*.gguf' ${
            lib.concatMapStrings (name: "! -name ${name}.gguf ") (lib.attrNames ggufs)
          }-delete
          rm -rf ${oldCache}
        '';
      };

      serve =
        name: flags:
        lib.concatStringsSep " " (
          [
            (lib.getExe' llama-cpp "llama-server")
            "--port \${PORT}"
            "--model ${gguf name}"
            "--n-gpu-layers 99"
            "--flash-attn on"
            "--parallel 1"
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
            # Daily coding. 21 GB at Q4_K_M, so 20 layers of experts stay in
            # system RAM to leave room for the desktop's VRAM.
            "qwen3.6-35b-a3b" = {
              cmd = serve "qwen3.6-35b-a3b" [
                "--ctx-size 65536"
                "--n-cpu-moe 20"
                "--ubatch-size 1024"
                "--batch-size 2048"
                "--cache-type-k q8_0"
                "--cache-type-v q8_0"
              ];
              ttl = 900;
            };
            # Quick questions and single-file edits. IQ3_XXS fits entirely in
            # VRAM for roughly twice the speed, but drifts further from the
            # full model, worst in long tool-calling sessions.
            "qwen3.6-35b-a3b-fast" = {
              cmd = serve "qwen3.6-35b-a3b-fast" [
                "--ctx-size 65536"
                "--cache-type-k q8_0"
                "--cache-type-v q8_0"
              ];
              ttl = 900;
            };
            # Agentic coding. An MoE trained for coding agents; 18.5 GB at
            # Q3_K_XL, so 20 layers of experts stay in system RAM. Samplers
            # are the model card's.
            "flint-1.1" = {
              cmd = serve "flint-1.1" [
                "--ctx-size 65536"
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
                "--mmproj ${gguf "gemma-4-26b-a4b-vision-mmproj"}"
                "--ctx-size 65536"
                "--n-cpu-moe 12"
                "--cache-type-k q8_0"
                "--cache-type-v q8_0"
              ];
              ttl = 900;
            };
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
