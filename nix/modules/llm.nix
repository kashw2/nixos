{ ... }:
{
  flake.nixosModules.llm =
    { pkgs, lib, ... }:
    let
      # On RDNA4, ROCm beats Vulkan at prompt processing and generation for
      # both dense and MoE models.
      llama-cpp = pkgs.llama-cpp-rocm;

      # Each model's GGUF is fetched from Hugging Face into llama-swap's cache
      # directory on its first start, so model weights never enter the store.
      # Without a file, repo carries a quant tag (repo:Q4_K_M) and llama.cpp
      # also fetches the repo's vision projector.
      serve =
        {
          repo,
          file ? null,
          flags,
        }:
        lib.concatStringsSep " " (
          [
            (lib.getExe' llama-cpp "llama-server")
            "--port \${PORT}"
            "--hf-repo ${repo}"
          ]
          ++ lib.optional (file != null) "--hf-file ${file}"
          ++ [
            "--n-gpu-layers 99"
            "--flash-attn on"
            "--parallel 1"
            "--jinja"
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
          # A model's first start downloads its GGUF before the server answers.
          healthCheckTimeout = 3600;
          models = {
            # Daily coding. 21 GB at Q4_K_M, so 20 layers of experts stay in
            # system RAM to leave room for the desktop's VRAM.
            "qwen3.6-35b-a3b" = {
              cmd = serve {
                repo = "mradermacher/Qwen3.6-35B-A3B-uncensored-heretic-i1-GGUF";
                file = "Qwen3.6-35B-A3B-uncensored-heretic.i1-Q4_K_M.gguf";
                flags = [
                  "--ctx-size 65536"
                  "--n-cpu-moe 20"
                  "--ubatch-size 1024"
                  "--batch-size 2048"
                  "--cache-type-k q8_0"
                  "--cache-type-v q8_0"
                ];
              };
              ttl = 900;
            };
            # Quick questions and single-file edits. IQ3_XXS fits entirely in
            # VRAM for roughly twice the speed, but drifts further from the
            # full model, worst in long tool-calling sessions.
            "qwen3.6-35b-a3b-fast" = {
              cmd = serve {
                repo = "mradermacher/Qwen3.6-35B-A3B-uncensored-heretic-i1-GGUF";
                file = "Qwen3.6-35B-A3B-uncensored-heretic.i1-IQ3_XXS.gguf";
                flags = [
                  "--ctx-size 65536"
                  "--cache-type-k q8_0"
                  "--cache-type-v q8_0"
                ];
              };
              ttl = 900;
            };
            # Agentic coding. An MoE trained for coding agents; 18.5 GB at
            # Q3_K_XL, so 20 layers of experts stay in system RAM. Samplers
            # are the model card's.
            "flint-1.1" = {
              cmd = serve {
                repo = "unsloth/flint-v1.1-GGUF";
                file = "flint-v1.1-UD-Q3_K_XL.gguf";
                flags = [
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
              };
              ttl = 900;
            };
            # The craft apps: sees their previews and screenshots. 16.8 GB at
            # Q4_K_M plus a 1.2 GB vision projector, so 12 layers of experts
            # stay in system RAM. Models that take images end in -vision.
            "gemma-4-26b-a4b-vision" = {
              cmd = serve {
                repo = "HauhauCS/Gemma4-26B-A4B-QAT-Uncensored-HauhauCS-Balanced-MTP:Q4_K_M";
                flags = [
                  "--ctx-size 65536"
                  "--n-cpu-moe 12"
                  "--cache-type-k q8_0"
                  "--cache-type-v q8_0"
                ];
              };
              ttl = 900;
            };
          };
        };
      };

      # The Radeon 610M iGPU enumerates as ROCm device 1; keep llama.cpp on the
      # RX 9070 XT.
      systemd.services.llama-swap.environment.HIP_VISIBLE_DEVICES = "0";
    };
}
