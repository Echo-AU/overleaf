#!/usr/bin/perl
# Tæller tegn MED mellemrum i et LaTeX-dokument, uden tabeller.
# Brug: perl tegntaeller.pl main.tex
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

my $hoved = $ARGV[0] // 'main.tex';
unless (-f $hoved) { print "(kan ikke finde $hoved)"; exit 0 }
my $t = eval { les($hoved) };
unless (defined $t) { (my $e = $@) =~ s/[^A-Za-z0-9 .:]//g; print "(fejl i tegntaeller: $e)"; exit 0 }

# Fjern tabeller (inkl. deres captions)
for my $env (qw(table\*? tabular\*? tabularx tabulary longtable supertabular tblr longtblr)) {
  1 while $t =~ s/\\begin\{($env)\}.*?\\end\{\1\}//gs;
}

# Kommandoer hvor kun SIDSTE argument er synlig tekst (farve/link fjernes)
$t =~ s/\\(?:textcolor|colorbox|href)\s*(?:\[[^\]]*\])?\s*\{[^{}]*\}/ /g;
$t =~ s/\\(?:color|rowcolor|cellcolor|columncolor)\s*(?:\[[^\]]*\])?\s*\{[^{}]*\}//g;

# Fjern kommandoer hvis argumenter ikke er synlig tekst
my $skjul = 'label|ref|eqref|autoref|cref|Cref|pageref|cite[tp]?|citeauthor|citeyear|nocite|'
  . 'includegraphics|bibliography|bibliographystyle|addbibresource|printbibliography|'
  . 'vspace|hspace|setlength|addtolength|newcommand|renewcommand|tegn|'
  . 'begin|end|usepackage|pagestyle|thispagestyle|setcounter|url|maketitle|tableofcontents|'
  . 'listoffigures|listoftables|newpage|clearpage|centering|noindent|item';
$t =~ s/\\(?:$skjul)(?![a-zA-Z])\*?(?:\s*\[[^\]]*\])*(?:\s*\{(?:[^{}]|\{[^{}]*\})*\})*//g;

# Specialtegn
$t =~ s/\\([%&\$#_{}])/$1/g;
$t =~ s/---/—/g; $t =~ s/--/–/g;
$t =~ s/``|''/"/g;
$t =~ s/~/ /g;
$t =~ s/\\\\(\[[^\]]*\])?/ /g;           # linjeskift

# Matematik: behold indholdet, fjern $-tegn
$t =~ s/\$//g;
$t =~ s/(?<!\\)[\^_]//g;

# Fjern resterende kommandonavne, men behold deres argumenter
$t =~ s/\\[a-zA-Z]+\*?(\s*\[[^\]]*\])?/ /g;
$t =~ s/\\.//g;
$t =~ s/[{}]//g;

# Saml al whitespace til ét mellemrum
$t =~ s/\s+/ /g;
$t =~ s/ ([.,;:!?)])/$1/g;
$t =~ s/^ | $//g;

print length($t);
print STDERR "\n--- talt tekst ---\n$t\n" if $ENV{VIS};
