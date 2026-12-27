#!/bin/bash
# Real files through convert-as; checks the words come out the other side.
cd "$(mktemp -d "$HOME/convert.XXXX")" || exit 1
HERE="${GITHUB_WORKSPACE:-$OLDPWD}"
C="$HERE/system_files/usr/libexec/xora/convert-as"
cp "$HERE"/tests/files/* .
mv letter.docx "My letter & café [1].docx"
bad=0
ok() { if grep -qF -- "$2" <<< "$3"; then echo "PASS  $1"; else echo "FAIL  $1 (wanted: $2; got: $(head -c 300 <<< "$3"))"; bad=1; fi; }
one() { /usr/bin/time -f "      %es, %M KB" bash "$C" "$1" save "$2"; }
flatpak --version; uname -m
one docpdf "My letter & café [1].docx"; ls -la; ls -la ~/.cache/xora/office ~/.cache/xora/office/fonts
L="$(pdftotext "My letter & café [1].pdf" - 2>&1)"
ok "Word to PDF, first page" "Hello from XORA" "$L"
ok "accents" "São Paulo" "$L"
ok "tables" "Hoodie" "$L"
ok "second page" "Pages:           2" "$(pdfinfo "My letter & café [1].pdf" 2>&1)"
one docpdf sales.xlsx; S="$(pdftotext sales.pdf - 2>&1)"
ok "Excel to PDF" "Mar" "$S"; ok "Excel does the sum" "540" "$S"
one docpdf deck.pptx
ok "PowerPoint to PDF" "Second slide" "$(pdftotext deck.pdf - 2>&1)"
ok "one page a slide" "Pages:           2" "$(pdfinfo deck.pdf 2>&1)"
one pdfpng deck.pdf; ok "PDF to pictures" "2" "$(ls "deck Pages"/*.png | wc -l)"
one pdfjpeg sales.pdf; find . -name '*.jpg'
one txt "My letter & café [1].docx"; ok "Word to plain text" "Hoodie" "$(cat "My letter & café [1].txt")"
printf 'plain notes, café\n' > notes.txt; one docpdf notes.txt; ok "text file to PDF" "café" "$(pdftotext notes.pdf - 2>&1)"
echo "not a document" > broken.docx; one docpdf broken.docx; ok "a broken file fails cleanly" "no" "$([[ -e broken.pdf ]] && echo yes || echo no)"
printf '\xd0\xcf\x11\xe0locked' > locked.xlsx; one docpdf locked.xlsx; ok "a locked file is refused" "no" "$([[ -e locked.pdf ]] && echo yes || echo no)"
ok "original untouched" "$(cksum < "$HERE/tests/files/letter.docx")" "$(cksum < "My letter & café [1].docx")"
ok "nothing left behind" "0" "$(ls -d ~/.cache/xora/office/job.* 2>/dev/null | wc -l)"
pdffonts "My letter & café [1].pdf"; du -sh ~/.cache/xora/office
exit $bad
