require 'spec_helper'

RSpec.describe 'LaTeX endnotes' do
  it 'places numbered notes at the list and links repeated citations when hyperref is loaded' do
    textile = <<~TEXTILE
      notelist:1^+.

      Ice is cold.[#cold] Potatoes are hot.[#hot] So is the sun.[#hot!]

      note#hot*. *Ouch.*
      note#cold!. Brrr.
      note#unused. [Uncited.]
    TEXTILE

    latex = RedCloth.new(textile).to_latex
    expect(latex).to start_with(<<~'LATEX'.chomp)
      \begin{enumerate}
        \item{} \ifdefined\hypertarget\hypertarget{redcloth-note-1}{}\fi{}Brrr.
        \item{} \ifdefined\hypertarget\hypertarget{redcloth-note-2}{}\fi{}\ifdefined\hyperlink\textsuperscript{\hyperlink{redcloth-noteref-2-1}{1}} \fi{}\ifdefined\hyperlink\textsuperscript{\hyperlink{redcloth-noteref-2-2}{2}} \fi{}\textbf{Ouch.}
        \item{} [Uncited.]
      \end{enumerate}
    LATEX
    expect(latex).to include(
      'Ice is cold.\ifdefined\hypertarget\hypertarget{redcloth-noteref-1-1}{}\fi{}\textsuperscript{\ifdefined\hyperlink\hyperlink{redcloth-note-1}{1}\else{1}\fi}',
      'So is the sun.\ifdefined\hypertarget\hypertarget{redcloth-noteref-2-2}{}\fi{}\textsuperscript{2}'
    )
  end

  it 'escapes the marker for an undefined endnote and retains legacy footnotes' do
    textile = "See[#missing] and see[1].\n\nfn1. A footnote.\n\nnotelist!."
    latex = RedCloth.new(textile).to_latex

    expect(latex).to include('Undefined Note [\#missing].', '\footnotemark[1]', '\footnotetext[1]{A footnote.}')
    expect(latex).not_to include('\hyperlink{redcloth-noteref-')
  end
end
