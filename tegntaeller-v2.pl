#!/usr/bin/perl
# Tæller "normale" tegn MED mellemrum i et LaTeX-dokument.
# Tæller IKKE: tabeller (inkl. captions), listings/kodeblokke, TikZ-tegninger,
# LaTeX-kommandoer, -options og -argumenter der ikke er synlig tekst (labels, refs,
# citater, \begin{figure}[H] osv.).
# Tæller: brødtekst, overskrifter, lister, figurtekster og inline-kode (\texttt).
# Brug: perl tegntaeller.pl frfr-main.tex      (VIS=1 skriver den talte tekst til stderr)
use strict; use warnings; use utf8;
use open qw(:std :encoding(UTF-8));

use File::Basename qw(dirname);

sub les {                       # læs fil og flet \input/\include/\subfile ind
  my ($f, $dir) = @_;
  my @kand = ($f, "$f.tex");
  push @kand, "$dir/$f", "$dir/$f.tex" if defined $dir;
  my ($fil) = grep { -f $_ } @kand;
  return '' unless $fil;
  open(my $fh, '<', $fil) or return '';
  local $/; my $t = <$fh>; close $fh;
  # Kun selve dokumentet (også for subfiles, som har deres egen preamble)
  $t = $1 if $t =~ /\\begin\{document\}(.*)\\end\{document\}/s;
  # Fjern alt mellem %TC:ignore og %TC:endignore (eller til filens slutning)
  $t =~ s/^[ \t]*%\s*TC:ignore\b.*?(?:^[ \t]*%\s*TC:endignore\b[^\n]*|\z)//msg;
  $t =~ s/(?<!\\)%.*$//mg;      # fjern kommentarer
  my $d = dirname($fil);
  $t =~ s/\\(?:input|include|subfile)\{([^}]+)\}/les($1, $d)/ge;
  return $t;
}

my $hoved = $ARGV[0] // 'frfr-main.tex';
unless (-f $hoved) { print "(kan ikke finde $hoved)"; exit 0 }
my $t = eval { les($hoved) };
unless (defined $t) { (my $e = $@) =~ s/[^A-Za-z0-9 .:]//g; print "(fejl i tegntaeller: $e)"; exit 0 }

# Optionelle [..] og obligatoriske {..} argumenter, med op til et par niveauers indlejring
my $opt = qr/\[(?:[^\[\]]|\[(?:[^\[\]]|\[[^\[\]]*\])*\])*\]/;
my $arg = qr/\{(?:[^{}]|\{(?:[^{}]|\{[^{}]*\})*\})*\}/;

# Synlige specialtegn (fra \_, \$, \verb|...| osv.) gemmes som pladsholdere, så de senere
# trin (fjern $, ^, _, {}, -- osv.) ikke rører dem. De gendannes lige før optællingen.
sub beskyt { my $s = shift; $s =~ s/([\\\$\^_{}%&#~\-`'])/chr(0xE000 + ord $1)/ge; $s }

# 1) Fjern hele miljøer der ikke er brødtekst: tabeller (inkl. captions), kode og tegninger
my @vaek = qw(table tabular tabularx tabulary longtable xltabular supertabular tblr longtblr
              lstlisting listing minted verbatim Verbatim tikzpicture);
for my $env (@vaek) {
  1 while $t =~ s/\\begin\{\Q$env\E\*?\}.*?\\end\{\Q$env\E\*?\}//gs;
}
# Kode hentet fra filer, og inline-verbatim (indholdet beholdes)
$t =~ s/\\(?:lstinputlisting|inputminted)\s*(?:$opt)?\s*$arg(?:\s*$arg)?//g;
$t =~ s/\\verb\*?(.)(.*?)\1/beskyt($2)/ge;
$t =~ s/\\(?:lstinline|mintinline)\s*(?:$opt)?(?:\s*$arg)?\s*(?:\{([^}]*)\}|(.)(.*?)\2)/beskyt(defined $1 ? $1 : $3)/ge;

# 2) Miljøstart: fjern options og argumenter, f.eks. \begin{figure}[H], \begin{tcolorbox}[...],
#    \begin{minipage}{0.5\textwidth}
$t =~ s/\\begin\{(?:minipage|wrapfigure|subfigure|multicols)\*?\}(?:\s*(?:$opt|$arg))*//g;
$t =~ s/\\begin\{[^}]*\}(?:[ \t]*\n?[ \t]*$opt)*//g;
$t =~ s/\\end\{[^}]*\}//g;

# 3) Kommandoer hvor kun SIDSTE argument er synlig tekst (farve/link fjernes)
$t =~ s/\\(?:textcolor|colorbox|href)\s*(?:$opt)?\s*$arg//g;
$t =~ s/\\(?:color|rowcolor|cellcolor|columncolor|definecolor)\s*(?:$opt)?\s*$arg(?:\s*$arg)*//g;

# 4) Kommandoer hvis argumenter ikke er synlig tekst
my $skjul = 'label|ref|eqref|autoref|cref|Cref|pageref|cite[tp]?|citeauthor|citeyear|nocite|footcite|'
  . 'includegraphics|includesvg|bibliography|bibliographystyle|addbibresource|printbibliography|'
  . 'vspace|hspace|vskip|hskip|setlength|addtolength|newcommand|renewcommand|providecommand|tegn|'
  . 'usepackage|pagestyle|thispagestyle|setcounter|addcontentsline|url|maketitle|tableofcontents|'
  . 'listoffigures|listoftables|newpage|clearpage|pagebreak|centering|raggedright|raggedleft|noindent|'
  . 'fontsize|selectfont|small|footnotesize|scriptsize|tiny|large|Large|LARGE|huge|Huge|normalsize|'
  . 'arraystretch|linewidth|textwidth|hline|cline|toprule|midrule|bottomrule|phantomsection|'
  . 'echologo|captionsetup|graphicspath|FloatBarrier';
$t =~ s/\\(?:$skjul)(?![a-zA-Z])\*?(?:\s*$opt)*(?:\s*$arg)*//g;

# \item[label]: behold label-teksten, fjern selve kommandoen
$t =~ s/\\item\s*\[([^\]]*)\]/ $1 /g;
$t =~ s/\\item(?![a-zA-Z])/ /g;

# 5) Specialtegn
$t =~ s/\\\\\*?(?:\s*$opt)?/ /g;          # linjeskift, inkl. \\[1mm]
$t =~ s/\\([%&\$#_{}])/beskyt($1)/ge;     # \% \& \$ \# \_ \{ \} er synlige tegn
$t =~ s/\\(?:LaTeXe|LaTeX|TeX)(?![a-zA-Z])(?:\{\})?/my $n = substr($&, 1); $n =~ s{\{\}}{}; $n =~ s{e$}{2e}; $n/ge;
$t =~ s/---/—/g; $t =~ s/--/–/g;
$t =~ s/``|''/"/g;
$t =~ s/(?<!\\)~/ /g;

# Matematik: behold indholdet, fjern $-tegn og ^/_
$t =~ s/(?<!\\)\$//g;
$t =~ s/(?<!\\)[\^_]//g;

# 6) Fjern resterende kommandonavne og deres options, men behold deres argumenter
#    Kommandoer giver ikke selv et tegn (\textbf{ord} midt i et ord må ikke tilføje mellemrum),
#    undtagen egentlige mellemrumskommandoer.
$t =~ s/\\(?:caption|footnote|part|chapter|section|subsection|subsubsection|paragraph|subparagraph)
          (?![a-zA-Z])\*?(?:\s*$opt)?\s*($arg)/ $1 /gx;     # overskrift = egen blok
$t =~ s/\\(?:quad|qquad|enspace|thinspace|space|hfill|hfil|par|newline|linebreak)(?![a-zA-Z])/ /g;
$t =~ s/\\[a-zA-Z@]+\*?(?:\s*$opt)?//g;
$t =~ s/\\[,;: ]/ /g;                      # \, \; \: \  er mellemrum
$t =~ s/\\[!\-\/]//g;                      # \! \- \/ er usynlige
$t =~ s/\\.//g;
$t =~ s/[{}]//g;

# Saml al whitespace til ét mellemrum
$t =~ s/\s+/ /g;
$t =~ s/ ([.,;:!?)\]])/$1/g;
$t =~ s/([(\[]) /$1/g;
$t =~ s/^ | $//g;
$t =~ s/([\x{E000}-\x{E0FF}])/chr(ord($1) - 0xE000)/ge;   # gendan beskyttede tegn

print length($t);
print STDERR "\n--- talt tekst ---\n$t\n" if $ENV{VIS};
