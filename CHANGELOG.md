# Changelog

## Unreleased

- Detect short legacy text, UTF-16, and binary data without scanning large
  character tables or every byte in Ruby. Four bytes of GBK took over 20 ms.
- Rank legacy encodings by how often their everyday characters occur. Short
  Japanese, Chinese, and Korean text with little kana or many ASCII letters was
  often taken for another language. Confidence values and the weight of hints
  changed with the scores.

## 0.1.0 - 2026-09-16

- Initial release
