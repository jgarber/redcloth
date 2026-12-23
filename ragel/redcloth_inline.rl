/*
 * redcloth_inline.rl
 *
 * Copyright (C) 2009 Jason Garber
 */
%%{

  machine redcloth_inline;

  # html
  start_tag_noactions = "<" Name space+ AttrSet* (AttrEnd)? ">" | "<" Name ">" ;
  empty_tag_noactions = "<" Name space+ AttrSet* (AttrEnd)? "/>" | "<" Name "/>" ;
  end_tag_noactions = "</" Name space* ">" ;
  any_tag_noactions = ( start_tag_noactions | empty_tag_noactions | end_tag_noactions ) ;
  
  start_tag = start_tag_noactions >X >A %T ;
  empty_tag = empty_tag_noactions >X >A %T ;
  end_tag = end_tag_noactions >X >A %T ;
  html_comment = ("<!-" ("-" when has_comment_end) (default+) :>> "-->") >X >A %T;
  html_break = ("<br" space* AttrSet* (AttrEnd)? "/"? ">" LF?) >X >A %T ;
  
  # links
  link_text_char = (default - [ "<>]) ;
  link_text_char_or_tag = ( link_text_char | any_tag_noactions ) ;
  link_mtext = ( link_text_char+ (mspace link_text_char+)* ) ;
  quoted_mtext = '"' link_mtext '"' ;
  link_mtext_including_tags = ( link_text_char_or_tag+ (mspace link_text_char_or_tag+)* ) ;
  mtext_including_quotes = (link_mtext ' "' link_mtext '" ' link_mtext?)+ ;
  link_says = ( C_noactions "."* " "* (quoted_mtext | mtext_including_quotes | link_mtext_including_tags ) ) >A %{ STORE("name"); } ;
  link_says_noquotes_noactions = ( C_noquotes_noactions "."* " "* ((link_mtext) -- '":') ) ;
  link = ( '"' link_says :>> '":' %A uri %{ STORE_URL("href"); } ) >X ;
  link_noquotes_noactions = ( '"' link_says_noquotes_noactions '":' uri ) ;
  bracketed_link = ( '["' link_says '":' %A uri %{ STORE("href"); } :> "]" ) >X ;

  # images
  image_title = ('(' when has_phrase_end) mtext ')' ;
  # A relative path needs a safe character before the title or closing '!'.
  # Skip percent escapes when looking for that character. After an attribute
  # (')', ']' or '}'), keep Ragel's original choice of where the src starts.
  image_uri = target | absolute_uri | absolute_path | (rel_path >when has_image_path) ;
  image_is = ( A2 C ". "? (image_uri image_title?) >A %{ STORE("src"); } ) ;
  image_link = ( ":" uri >A %{ STORE_URL("href"); } ) ;
  image = ( "!" image_is :> "!" %A image_link? ) >X %SET_ATTR ;
  # The closing bracket delimits the URL. Rewinding to trim punctuation
  # here would make the scanner process the same suffix repeatedly.
  bracketed_image_link = ( ":" uri >A %{ STORE_URL_VALUE("href"); } ) ;
  bracketed_image = ( "[!" image_is :> "!" %A bracketed_image_link? :> "]" ) >X %SET_ATTR ;

  # footnotes
  footno = "[" >X %A digit+ %T "]" ;
  endnote_ref = ("[" >X C_CLASS_ID? "#" endnote_label >A %{ STORE("label"); }
    ("!" %{ ASET("no_link", "true"); })? ("]" when endnotes_enabled)) %SET_ATTR ;

  # markup
  cell_pre_code_prefix = "<code" ((space - LF) (default - [<>])*)? ;
  pre_tag_start = pre_tag_prefix (">" when has_cell_pre_end)
    (space* cell_pre_code_prefix (">" when allow_raw_code_in_pre))? ;
  code_tag_start = code_tag_prefix (">" when allow_raw_code) ;
  end_markup_phrase = (" " | PUNCT | EOF | LF) @{ fhold; };
  inline_code = ("@" when has_phrase_end) >X mtext >A %T :> "@" ;
  code = inline_code | (("[" ("@" when has_bracketed_code_end)) >X default+ >A %T :>> "@]") ;
  # A '<' outside an attribute value ends a malformed opening tag.
  script_attributes = ((default - [<>"']) | '"' (default - '"')* '"' | "'" (default - "'")* "'")* ;
  script_tag = ( "<scrip" ("t" when has_script_end) script_attributes ">" (default+ -- "</script>") "</script>" LF? ) >X >A %T ;
  strong = "["? ("*" when has_phrase_end) >X mtext >A %T :> "*" "]"? ;
  b = "["? "**" >X mtext >A %T :> "**" "]"? ;
  mtext_excluding_underscore = mtext -- "_" ;
  apostrophe = "'" | 0xe2 0x80 0x99 ;
  following_apostrophe = apostrophe phrase? ;
  apostrophe_boundary = "_" apostrophe alpha* [.,:;!?]+ (mspace | "(" | "[") ;
  emtext = (mtext_excluding_underscore ("_" mtext_excluding_underscore)*) -- apostrophe_boundary ;
  # Keep internal underscores, but stop at punctuation that separates phrases.
  sentence_punctuation = [.,:;!?] ;
  closing_bracket = ")" | "]" ;
  em_boundary = "_" closing_bracket* sentence_punctuation (sentence_punctuation | closing_bracket)*
    (mspace | "(" | "[") ;
  em_phrase = emtext -- em_boundary ;
  parenthesized_em = ("_" when after_open_paren) >X (em_phrase -- "_)") >A %T "_" ;
  bracketed_em = "[_" >X (emtext -- "_]") >A %T "_" "]"? ;
  em = (("_" when !after_open_paren) >X em_phrase >A %T "_" "]"?)
    | parenthesized_em | bracketed_em ;
  i = "["? "__" >X emtext >A %T :>> ("__" "]"?) ;
  # A change marker can wrap a literal span, but cannot close inside it.
  ignore_opener = "=" ("=" when has_ignore_end) ;
  literal_opener = notextile_start | ignore_opener ;
  literal_span = (notextile_start default* :>> "</notextile>") | (ignore_opener mtext :> "==") ;
  change_word = chars -- literal_opener ;
  change_chunk = change_word | (change_word? literal_span (change_word? literal_span)* change_word?) ;
  change_text = change_chunk (mspace change_chunk)* ;
  del = ("[" ("-" when has_bracketed_phrase_end)) >X C change_text >A %T :>> "-]" ;
  emdash_parenthetical_phrase_with_spaces = " -- " mtext " -- " ;
  del_opener = "-" when has_phrase_end ;
  del_phrase = (( " " >A %{ STORE("beginning_space"); } del_opener | del_opener when starts_line) >X C change_text >A %T :>> ( "-" end_markup_phrase )) - emdash_parenthetical_phrase_with_spaces ;
  ins = "["? ("+" when has_phrase_end) >X change_text >A %T :> "+" "]"? ;
  sup = ("[" ("^" when has_bracketed_phrase_end)) >X mtext >A %T :> "^]" ;
  sup_phrase = ( "^" when starts_phrase when has_phrase_end) >X ( mtext ) >A %T :>> ( "^" end_markup_phrase ) ;
  sub = ("[" ("~" when has_bracketed_phrase_end)) >X mtext >A %T :> "~]" ;
  sub_phrase = ( "~" when starts_phrase when has_phrase_end) >X ( mtext ) >A %T :>> ( "~" end_markup_phrase ) ;
  span = ("[" ("%" when has_bracketed_phrase_end)) >X mtext >A %T :> "%]" ;
  span_phrase = (("%" when starts_phrase when has_phrase_end) >X ( mtext ) >A %T :>> ( "%" end_markup_phrase )) ;
  cite = "["? ("?" ("?" when has_phrase_end)) >X mtext >A >ATTR :>> ("?" @T ( "?" | "?" @{ STORE_ATTR("text"); } "?" %SET_ATTR ))  "]"? ;
  ignore = "["? "==" >X %A mtext %T :> "==" "]"? ;
  snip = "["? "```" >X %A mtext %T :> "```" "]"? ;
  
  # quotes
  quote1 = ("'" when has_phrase_end) >X %A mtext %T :> "'" ;
  non_quote_chars_or_link = (chars -- '"') | link_noquotes_noactions ;
  mtext_inside_quotes = ( non_quote_chars_or_link (mspace non_quote_chars_or_link)* ) ;
  html_tag_up_to_attribute_quote = "<" Name space+ NameAttr space* "=" space* ;
  quote2 = ('"' >X %A ( mtext_inside_quotes - (mtext_inside_quotes html_tag_up_to_attribute_quote ) ) %T :> '"' ) ;
  multi_paragraph_quote = (('"' when starts_line) >X  %A ( chars -- '"' ) %T );
  
  # glyphs
  ellipsis = ( " "? >A %T "..." ) >X ;
  emdash = "--" ;
  arrow = "->" ;
  endash = " - " ;
  acronym = ( [A-Z] >A [A-Z0-9]{1,} %T ("(" when has_acronym_end) default+ >A %{ STORE("title"); } :> ")" ) >X ;
  caps_noactions = upper{3,} ;
  caps = ( caps_noactions >A %*T ) >X ;
  dim_digit = [0-9.]+ ;
  prime = ("'" | '"')?;
  dim_noactions = dim_digit prime (("x" | " x ") dim_digit prime) %T (("x" | " x ") dim_digit prime)? ;
  dim = (dim_noactions >when has_dimension) >X >A %T ;

  # Match dimension-like identifiers as text before the dimension rule.
  dim_pair = digit+ "x" digit+ ;
  identifier_part = alnum* -- dim_pair ;
  identifier_word = alnum+ -- dim_pair ;
  key_separator = [\-_] ;
  key_word = identifier_word & (alnum* (alpha - [xX]) alnum*) ;
  dim_key = key_word key_separator identifier_part dim_pair alnum* (key_separator alnum+)* ;
  dim_serial = dim_pair (alpha - [xX]) alpha* digit+ alpha alnum* ;
  file_separator = [._\-] ;
  # Keep filename lookahead bounded across repeated separators and dimensions.
  dim_filename = (identifier_word file_separator)? identifier_part dim_pair identifier_part
    (file_separator identifier_word)* "." alpha alnum* (file_separator alnum+)* ;
  hexadecimal = "0x" xdigit+ ("_" xdigit+)* ;
  tm = [Tt] [Mm] ;
  trademark = " "? ( "[" tm "]" | "(" tm ")" ) ;
  reg = [Rr] ;
  registered = " "? ( "[" reg "]" | "(" reg ")" ) ;
  cee = [Cc] ;
  copyright = ( "[" cee "]" | "(" cee ")" ) ;
  entity = ( "&" %A ( '#' digit+ | ( alpha ( alpha | digit )+ ) ) %T ';' ) >X ;
  
  # info
  redcloth_version = "[RedCloth::VERSION]" ;

  other_phrase = phrase -- dim_noactions;

  pre_tag := |*
    (code_tag_end space*)? pre_tag_close { CAT(block); fgoto main; };
    (utf8_character | default) => esc_pre;
  *|;

  code_tag := |*
    code_tag_end { CAT(block); fgoto main; };
    (utf8_character | default) => esc_pre;
  *|;

  svg_inline := |*
    svg_close_tag when svg_outermost { SVG_RENDER(block); fgoto main; };
    svg_close_tag { SVG_CLOSE(); };
    svg_open_tag { SVG_OPEN(); };
    svg_content;
    EOF { SVG_END_AT_EOF(); SVG_RENDER(block); fgoto main; };
  *|;

  apostrophe_suffix := |*
    following_apostrophe => esc;
    any { fhold; fgoto main; };
  *|;

  main := |*
    svg_open_tag { SVG_BEGIN(); fgoto svg_inline; };
    svg_empty_tag { SVG_BEGIN(); SVG_RENDER(block); };
    
    image { PARSE_IMAGE_ATTR("src"); INLINE(block, "image"); };
    bracketed_image { PARSE_IMAGE_ATTR("src"); INLINE(block, "image"); };
    
    link { PARSE_LINK_ATTR("name"); PASS(block, "name", "link"); };
    bracketed_link { PARSE_LINK_ATTR("name"); PASS(block, "name", "link"); };
    
    code { PASS_CODE(block, "text", "code"); };
    inline_code following_apostrophe >B {
      PASS_CODE(block, "text", "code");
      fexec(bck); fgoto apostrophe_suffix;
    };
    pre_tag_start { RAW_PREFORMATTED(block); fgoto pre_tag; };
    code_tag_start { RAW_PREFORMATTED(block); fgoto code_tag; };
    # Consume the same opener when there is no closer to avoid retrying its suffix.
    code_tag_prefix ">" => esc_pre;
    notextile { INLINE(block, "notextile"); };
    strong { PARSE_ATTR("text"); PASS(block, "text", "strong"); };
    b { PARSE_ATTR("text"); PASS(block, "text", "b"); };
    strong following_apostrophe >B {
      PARSE_ATTR("text"); PASS(block, "text", "strong");
      fexec(bck); fgoto apostrophe_suffix;
    };
    b following_apostrophe >B {
      PARSE_ATTR("text"); PASS(block, "text", "b");
      fexec(bck); fgoto apostrophe_suffix;
    };
    em { PARSE_ATTR("text"); PASS(block, "text", "em"); };
    i { PARSE_ATTR("text"); PASS(block, "text", "i"); };
    em following_apostrophe >B {
      PARSE_ATTR("text"); PASS(block, "text", "em");
      fexec(bck); fgoto apostrophe_suffix;
    };
    i following_apostrophe >B {
      PARSE_ATTR("text"); PASS(block, "text", "i");
      fexec(bck); fgoto apostrophe_suffix;
    };
    del { PASS(block, "text", "del"); };
    del_phrase { PASS(block, "text", "del_phrase"); };
    ins { PARSE_ATTR("text"); PASS(block, "text", "ins"); };
    ins following_apostrophe >B {
      PARSE_ATTR("text"); PASS(block, "text", "ins");
      fexec(bck); fgoto apostrophe_suffix;
    };
    sup { PARSE_ATTR("text"); PASS(block, "text", "sup"); };
    sup_phrase { PARSE_ATTR("text"); PASS(block, "text", "sup_phrase"); };
    sub { PARSE_ATTR("text"); PASS(block, "text", "sub"); };
    sub_phrase { PARSE_ATTR("text"); PASS(block, "text", "sub_phrase"); };
    span { PARSE_ATTR("text"); PASS(block, "text", "span"); };
    span_phrase { PARSE_ATTR("text"); PASS(block, "text", "span_phrase"); };
    cite { PARSE_ATTR("text"); PASS(block, "text", "cite"); };
    ignore { INLINE(block, "notextile"); };
    snip { PASS(block, "text", "snip"); };
    quote1 { PASS(block, "text", "quote1"); };
    quote2 { PASS(block, "text", "quote2"); };
    multi_paragraph_quote { PASS(block, "text", "multi_paragraph_quote"); };
    
    ellipsis { INLINE(block, "ellipsis"); };
    emdash { INLINE(block, "emdash"); };
    endash { INLINE(block, "endash"); };
    arrow { INLINE(block, "arrow"); };
    caps { INLINE(block, "caps"); };
    acronym { INLINE(block, "acronym"); };
    (hexadecimal | dim_key | dim_serial | dim_filename) => esc;
    dim { INLINE(block, "dim"); };
    trademark { INLINE(block, "trademark"); };
    registered { INLINE(block, "registered"); };
    copyright { INLINE(block, "copyright"); };
    footno { PASS(block, "text", "footno"); };
    endnote_ref { INLINE(block, "endnote_reference"); };
    entity { INLINE(block, "entity"); };
    
    script_tag { INLINE(block, "inline_html"); };
    start_tag { INLINE(block, "inline_html"); };
    end_tag { INLINE(block, "inline_html"); };
    empty_tag { INLINE(block, "inline_html"); };
    html_comment { INLINE(block, "inline_html"); };
    html_break { INLINE(block, "inline_html"); };
    
    redcloth_version { INLINE(block, "inline_redcloth_version"); };
    
    other_phrase => esc;
    # Consume a failed run together so image lookahead does not retry each suffix.
    "!"+ => esc;
    PUNCT => esc;
    space => esc;
    
    EOF;
    
  *|;

}%%;
