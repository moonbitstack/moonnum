// PEP 3101 format-specification mini-language parser and shared layout helpers.

///|
priv struct Spec {
  mut fill : Char
  mut align : Char
  mut sign : Char
  mut neg0 : Bool
  mut alt : Bool
  mut zero : Bool
  mut width : Int32
  mut group : Char
  mut precision : Int32
  mut ty : Char
  mut ty_at : Int32
}

///|
fn is_align(c : Char) -> Bool {
  c == '<' || c == '>' || c == '^' || c == '='
}

///|
fn is_type(c : Char) -> Bool {
  match c {
    'b'
    | 'c'
    | 'd'
    | 'e'
    | 'E'
    | 'f'
    | 'F'
    | 'g'
    | 'G'
    | 'n'
    | 'o'
    | 'x'
    | 'X'
    | '%' => true
    _ => false
  }
}

///|
fn parse_spec(text : StringView) -> Spec raise Refused {
  let s = text.to_owned()
  let n = s.length()
  let mut i = 0
  let spec : Spec = {
    fill: ' ',
    align: '>',
    sign: '\u{0}',
    neg0: false,
    alt: false,
    zero: false,
    width: -1,
    group: '\u{0}',
    precision: -1,
    ty: '\u{0}',
    ty_at: 0,
  }
  let mut align_given = false
  let mut fill_given = false
  if n >= 2 && is_align(s.get_char(1).unwrap()) {
    spec.fill = s.get_char(0).unwrap()
    spec.align = s.get_char(1).unwrap()
    fill_given = true
    align_given = true
    i = 2
    if spec.fill == '{' || spec.fill == '}' {
      malformed(0, "invalid fill character")
    }
  } else if n >= 1 && is_align(s.get_char(0).unwrap()) {
    spec.align = s.get_char(0).unwrap()
    align_given = true
    i = 1
  }
  if i < n {
    match s.get_char(i).unwrap() {
      '+' | '-' | ' ' => {
        spec.sign = s.get_char(i).unwrap()
        i += 1
      }
      _ => ()
    }
  }
  if i < n && s.get_char(i) == Some('z') {
    spec.neg0 = true
    i += 1
  }
  if i < n && s.get_char(i) == Some('#') {
    spec.alt = true
    i += 1
  }
  if !fill_given && i < n && s.get_char(i) == Some('0') {
    spec.fill = '0'
    if !align_given {
      spec.align = '='
    }
    i += 1
  }
  let mut width = 0
  let mut width_seen = false
  while i < n && is_digit(s.get_char(i).unwrap()) {
    width = width * 10 + s.get_char(i).unwrap().to_int() - '0'.to_int()
    width_seen = true
    i += 1
  }
  if width_seen {
    spec.width = width
  }
  spec.zero = spec.fill == '0' && spec.align == '='
  if i < n && s.get_char(i) == Some(',') {
    spec.group = ','
    i += 1
  }
  if i < n && s.get_char(i) == Some('_') {
    if spec.group != '\u{0}' {
      malformed(i, "cannot specify both ',' and '_'")
    }
    spec.group = '_'
    i += 1
  }
  if i < n && s.get_char(i) == Some('.') {
    let dot = i
    i += 1
    let mut precision = 0
    let mut seen = false
    while i < n && is_digit(s.get_char(i).unwrap()) {
      precision = precision * 10 +
        s.get_char(i).unwrap().to_int() -
        '0'.to_int()
      seen = true
      i += 1
    }
    if !seen {
      malformed(dot, "format specifier missing precision")
    }
    spec.precision = precision
  }
  if n - i > 1 {
    malformed(i, "invalid format specifier")
  }
  if n - i == 1 {
    let c = s.get_char(i).unwrap()
    if !is_type(c) {
      malformed(i, "unknown presentation type")
    }
    spec.ty = c
    spec.ty_at = i
  }
  spec
}

///|
fn grouped_len(digits : Int32, size : Int32) -> Int32 {
  if digits <= 0 || size <= 0 {
    digits
  } else {
    digits + (digits - 1) / size
  }
}

///|
fn split_sign(text : String) -> (Char, String) {
  if text.length() > 0 {
    match text.get_char(0).unwrap() {
      '-' => return ('-', slice(text, 1, text.length()))
      '+' => return ('+', slice(text, 1, text.length()))
      _ => ()
    }
  }
  ('\u{0}', text)
}

///|
fn layout_number(
  sign : Char,
  prefix : String,
  int_digits : String,
  tail : String,
  spec : Spec,
  sep : Char,
  size : Int32,
) -> String {
  let sign_text = if sign == '\u{0}' { "" } else { sign.to_string() }
  let fixed = sign_text.length() + prefix.length() + tail.length()
  let mut digits = int_digits
  let mut grouped = if sep == '\u{0}' || digits == "" {
    digits
  } else {
    group_digits(digits, sep, size)
  }
  if spec.zero && spec.width > 0 && digits != "" {
    let target = spec.width - fixed
    if grouped_len(digits.length(), if sep == '\u{0}' { 1 } else { size }) <
      target &&
      target > digits.length() {
      let wanted = target * size / (size + 1) + 1
      let mut d = if wanted < digits.length() {
        digits.length()
      } else {
        wanted
      }
      while grouped_len(d, size) < target {
        d += 1
      }
      while d > digits.length() && grouped_len(d - 1, size) >= target {
        d -= 1
      }
      digits = repeat_char('0', d - digits.length()) + digits
      grouped = if sep == '\u{0}' {
        digits
      } else {
        group_digits(digits, sep, size)
      }
    }
  }
  let content = prefix + grouped + tail
  let padding = spec.width - sign_text.length() - content.length()
  if padding <= 0 {
    return sign_text + content
  }
  match spec.align {
    '<' => sign_text + content + repeat_char(spec.fill, padding)
    '^' => {
      let left = padding / 2
      repeat_char(spec.fill, left) +
      sign_text +
      content +
      repeat_char(spec.fill, padding - left)
    }
    '=' => sign_text + prefix + repeat_char(spec.fill, padding) + grouped + tail
    _ => repeat_char(spec.fill, padding) + sign_text + content
  }
}

///|
fn layout_text(text : String, spec : Spec) -> String {
  let padding = spec.width - text.length()
  if padding <= 0 {
    return text
  }
  match spec.align {
    '<' => text + repeat_char(spec.fill, padding)
    '^' => {
      let left = padding / 2
      repeat_char(spec.fill, left) +
      text +
      repeat_char(spec.fill, padding - left)
    }
    _ => repeat_char(spec.fill, padding) + text
  }
}

///|
fn grouping_for(spec : Spec, ty : Char) -> (Char, Int32) {
  match spec.group {
    ',' => (',', 3)
    '_' =>
      match ty {
        'b' | 'o' | 'x' | 'X' => ('_', 4)
        _ => ('_', 3)
      }
    _ => ('\u{0}', 3)
  }
}

///|
fn digits_in_base(n : @bigint.BigInt, base : Int32, upper : Bool) -> String {
  let text = n.to_string(radix=base)
  if upper {
    let sb = StringBuilder()
    for i in 0..<text.length() {
      sb.write_char(text.get_char(i).unwrap().to_ascii_uppercase())
    }
    sb.to_string()
  } else {
    text
  }
}

///|
fn signed_exponent(exp : Int32) -> String {
  let sign = if exp < 0 { "-" } else { "+" }
  let magnitude = if exp < 0 { -exp } else { exp }
  if magnitude < 10 {
    sign + "0" + magnitude.to_string()
  } else {
    sign + magnitude.to_string()
  }
}

///|
fn strip_zeros_or_empty(text : String) -> String {
  let mut n = text.length()
  while n > 0 && text.get_char(n - 1) == Some('0') {
    n -= 1
  }
  slice(text, 0, n)
}

///|
fn sign_char_for(negative : Bool, spec : Spec) -> Char {
  if negative {
    '-'
  } else {
    match spec.sign {
      '+' => '+'
      ' ' => ' '
      _ => '\u{0}'
    }
  }
}

///|
fn format_special_kind(kind : Kind, spec : Spec) -> String {
  let upper = spec.ty == 'E' || spec.ty == 'F' || spec.ty == 'G'
  let (neg, word) = match kind {
    NotANumber => (false, if upper { "NAN" } else { "nan" })
    PositiveInfinity => (false, if upper { "INF" } else { "inf" })
    NegativeInfinity => (true, if upper { "INF" } else { "inf" })
    Finite => (false, "")
  }
  let sign = sign_char_for(neg, spec)
  let sign_text = if sign == '\u{0}' { "" } else { sign.to_string() }
  if spec.align == '=' && spec.width > sign_text.length() + word.length() {
    let pad = spec.width - sign_text.length() - word.length()
    sign_text + repeat_char(spec.fill, pad) + word
  } else {
    layout_text(sign_text + word, spec)
  }
}
