# Third-party notices

Dzyn is licensed under the GNU General Public License v3.0 or later (see `LICENSE`).

## tinyasr and its speech models
https://github.com/dkaraush/tinyasr by dkaraush, GPL-3.0-or-later, including the model files.
Dzyn builds it from commit `bcf0eb100590d737f07952736d9391fa18d88c49` with changes of its own
(`scripts/tinyasr-language.patch`, December 2026): a live session keeps the evidence of earlier passes before it
switches language, and a pass that wrote no words does not count.

## YODAS v3
Per the tinyasr README, the models were trained primarily on YODAS v3 (ESPnet, CC BY 3.0):
https://huggingface.co/datasets/espnet/yodas3 — see the dataset card for per-source attribution.

## Silero VAD
https://github.com/snakers4/silero-vad

MIT License

Copyright (c) 2020-present Silero Team

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated
documentation files (the "Software"), to deal in the Software without restriction, including without limitation the
rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit
persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the
Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE
WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR
OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
