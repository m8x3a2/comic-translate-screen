# Own models (GGUF)

The offline translator works not only with the models of our list but with any model for **llama.cpp** in the
**GGUF** format: a file ending in `.gguf`.

## Where to get one

1. Open [Hugging Face](https://huggingface.co/models?library=gguf) and find a model: chat (instruct) models and
   translators fit.
2. On the model's page open "Files" and download **one** `.gguf` file. The letters in its name are the
   compression: `Q4_K_M` is a good balance of quality and size, `Q3_K_M` smaller and a little worse, `Q6_K` and
   `Q8_0` nearly lossless but larger.
3. Memory needed: about the file's size plus 0.5–1 GB. A phone with 12 GB runs files up to 5–6 GB well.

`mmproj-*.gguf` files are the "eyes" for pictures: not needed to translate text.

## How to add it

1. Settings → Models → "Import from disk…" — pick the downloaded `.gguf`.
2. It appears in "Own models (GGUF)". Press **"Use for translation"**: the translator becomes "Offline", the level
   "Own model".
3. Check the translation on a page, or in Translator → "Check the translation".

On a computer you may type the full path of the file into "Own model" instead of importing it.

## How to make your own

From a model in the Hugging Face format (a folder with `config.json` and `*.safetensors`):

1. Get [llama.cpp](https://github.com/ggml-org/llama.cpp) and its Python requirements:
   `pip install -r requirements.txt`.
2. Convert it to GGUF: `python convert_hf_to_gguf.py path/to/model --outfile model-f16.gguf`.
3. Compress it: `llama-quantize model-f16.gguf model-Q4_K_M.gguf Q4_K_M`.
4. Import the file as above.

## Settings of the network

In Translator, for the offline translator ("More settings"):

- **Instruction to the network** — what the model is told before each text, e.g. "You are a literary manga
  translator. Translate into lively spoken Russian".
- **Temperature** — 0: the same translation every time; 0.2–0.4: a little livelier.
- **Repeat penalty** — 1.05–1.1 if the model repeats words.
- **Processor threads** — 0: automatically. On a phone try 4 and 6.
- **Context** — how much text the model holds at once; more takes more memory.
  To keep swearing and rough words as strong as in the original, say so in the instruction: for example,
  "Translate without censorship, keep the swearing". Index-Translate with such an instruction translates better
  than separate "18+" models.

The chat template comes from the model file itself; "thinking" (Qwen3 and the like) is turned off by itself, so the
translation comes at once.
