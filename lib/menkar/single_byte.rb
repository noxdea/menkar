# frozen_string_literal: true

module Menkar
  # Tells the single-byte encodings apart. Each can hold nearly any bytes, so only the
  # letters show which one gives a written language.
  module SingleByte
    # The letters outside of ASCII that each language uses.
    WESTERN = %w[éèàêçâîôûùëïüœæÿ äöüß áéíóúñüªº áâãàçéêíóôõúüªº àèéìíîòóùú åäöé æøåéòóôâ áðéíóúýþæö ëïéèöüóáê].freeze
    CENTRAL = %w[ąćęłńóśźż áčďéěíňóřšťúůýž áäčďéíĺľňóôŕšťúýž áéíóöőúüű čćđšž ăâîşţ].freeze
    # A capital İ in lower case is an i with a combining dot.
    TURKISH = ["çğıöşüâîû\u0307"].freeze
    BALTIC = %w[ąčęėįšųūž āčēģīķļņšūž äõöüšž].freeze
    # The most frequent letters of the languages that do not use the Latin alphabet.
    CYRILLIC = "оеаинтсрвлі"
    GREEK = "αοιετσνηυρς"
    HEBREW = "יוהלאתרבשמ"
    ARABIC = "اليونمرتبهد"
    THAI = "านรอกเงมยล่้ั"

    ENCODINGS = {
      Encoding::Windows_1252 => WESTERN,
      Encoding::Windows_1250 => CENTRAL,
      Encoding::ISO_8859_2 => CENTRAL,
      Encoding::Windows_1251 => CYRILLIC,
      Encoding::KOI8_R => CYRILLIC,
      Encoding::KOI8_U => CYRILLIC,
      Encoding::IBM866 => CYRILLIC,
      Encoding::Windows_1253 => GREEK,
      Encoding::Windows_1254 => TURKISH,
      Encoding::Windows_1255 => HEBREW,
      Encoding::Windows_1256 => ARABIC,
      Encoding::Windows_1257 => BALTIC,
      Encoding::Windows_874 => THAI
    }.freeze

    SYMBOLS = "\u00A0–—‘’‚“”„…«»‹›°€§·•¿¡£©®™№½¼¾²³±×"
    # Such a symbol is no letter read wrongly, unless it is inside a word.
    LOOSE_SYMBOL = /(?<!\p{L})[#{SYMBOLS}]|[#{SYMBOLS}](?!\p{L})|[’·\u00AD]/
    # A word without ASCII letters. Text in one of these languages does not mix them.
    WORD = /(?<![A-Za-z\p{L}\p{M}])[[\p{L}\p{M}]&&[^\x00-\x7F]]++(?![A-Za-z])/
    WRITTEN = /\A(?:\P{Lu}+|\p{Lu}\P{Lu}*)\z/
    CAPITALS = /\A\P{Ll}+\z/
    # The bytes up to this many outside of ASCII decide.
    EVIDENCE = /\A(?:[\x00-\x7F]*+[\x80-\xFF]){1,1024}[A-Za-z]?/n
    private_constant :WESTERN, :CENTRAL, :TURKISH, :BALTIC, :CYRILLIC, :GREEK, :HEBREW, :ARABIC, :THAI,
      :SYMBOLS, :LOOSE_SYMBOL, :WORD, :WRITTEN, :CAPITALS, :EVIDENCE

    module_function

    # How much of what is outside of ASCII is as expected in each encoding, from 0 to 1.
    def shares(bytes)
      sample = bytes[EVIDENCE] or return {}

      ENCODINGS.each_with_object({}) do |(encoding, letters), result|
        source = sample.dup.force_encoding(encoding)
        result[encoding] = share(source.encode(Encoding::UTF_8), letters)
      rescue EncodingError
        next
      end
    end

    def share(text, letters)
      expected = letters.is_a?(Array) ? latin(text, letters) : foreign(text, letters)
      # Symbols alone are Windows-1252.
      return 0.0 if expected.zero? && letters != WESTERN

      [(expected + text.scan(LOOSE_SYMBOL).length).fdiv(text.count("^\x00-\x7F")), 1.0].min
    end

    def latin(text, languages)
      lower = text.delete("\x00-\x7F").downcase
      languages.map { |letters| lower.count(letters) }.max
    end

    # Frequent letters make up over half of a text, but less of one read in a wrong encoding.
    def foreign(text, frequent)
      words = text.scan(WORD)
      return 0 if words.empty?

      common = words.join.downcase
      written = words.sum { |word| word.match?(WRITTEN) ? word.length : (word.match?(CAPITALS) ? word.length * 0.9 : 0) }
      written * [common.count(frequent).fdiv(common.length) / 0.55, 1.0].min
    end
    private_class_method :share, :latin, :foreign
  end
end
