{
  config,
  ...
}:
let
  # Fetch first, then paste the resulting snapshot directory hash:
  # hf download unsloth/Qwen4-35B-A3B-GGUF --include "UD-Q8_K_XL/*"
  snapshot = "${config.services.llm-services.modelCacheDir}/models--unsloth--Qwen4-35B-A3B-GGUF/snapshots/252c8a4e6592fd0e6e9a603f0230eb55eddcbe5c";
in
{
  # 35B MoE (256 experts, 8 routed + 1 shared = 3B active) + 20B engram + 2B MTP.
  # UD-Q8_K_XL is 62.3 GB across 2 shards (40.5 GB model/MTP + 21.8 GB Q8_0 engram).
  # Requires llama.cpp with ggml-org/llama.cpp#33626 (v1.1.1+).
  services.llm-services.models.qwen4-35b-a3b = {
    description = "Qwen4-35B-A3B";
    role = "coding-agent";
    port = 8014;

    hfRepo = null;
    modelPath = "${snapshot}/UD-Q8_K_XL/Qwen4-35B-A3B-UD-Q8_K_XL-00001-of-00002.gguf";

    # 30 Gated DeltaNet layers + 10 Qwen Sparse Attention layers (2 KV heads):
    # 256k f16 KV cache is ~5 GiB (can push to 524288 once verified with `free -g`).
    ctxSize = 262144;
    threads = 8;
    kvCacheType = "f16";
    batchSize = 4096;
    ubatchSize = 2048;

    # Uses the embedded GGUF template + Qwen4 tool/thinking parser (#33626).
    # Mid-conversation `system`/`developer` messages from Claude Code work natively.
    jinja = true;

    extraFlags = [
      # Keep the 21.8 GB engram table out of GPU UMA allocation; Linux page cache
      # holds hot rows in spare system RAM automatically.
      "--load-mode mmap"
      "--lazy-mode on"
      "-ot per_layer_token_embd=CPU"

      "--no-mmproj"

      # MTP head is embedded in shard 1 (no --model-draft file needed).
      "--spec-type draft-mtp"
      "--spec-draft-n-max 2"

      "--min-p 0.0"
    ];

    reasoning = "auto";
    reasoningFormat = "deepseek";

    # Qwen4 Thinking Mode model-card parameters (defaults to `high` effort).
    sampling = {
      temp = 1.0;
      topP = 0.95;
      topK = 20;
      presencePenalty = 0.0;
    };

    aliases = {
      # Default (`high` effort): snappier than Flash-Next's old `xhigh` default.
      "qwen4" = { };

      # Parity with Qwen3.8-Flash-Next's old default depth for hard debugging.
      "qwen4-xhigh".extra_body.chat_template_kwargs.reasoning_effort = "xhigh";

      # Minimal thinking overhead for multi-turn tool loops.
      "qwen4-low".extra_body.chat_template_kwargs.reasoning_effort = "low";

      # Non-thinking mode with Qwen4's separate non-thinking sampling profile.
      "qwen4-fast".extra_body = {
        temperature = 0.7;
        top_p = 0.8;
        top_k = 20;
        presence_penalty = 1.5;
        chat_template_kwargs.enable_thinking = false;
      };
    };
  };
}
