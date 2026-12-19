#!/bin/bash
# System packages added to or removed from the base.
# Rule: RPMs only for things that must be part of the OS. User apps are Flatpaks.
# Every package added must justify itself against the speed budget.

set -ouex pipefail

# "Save As" and "Send to Phone As" in Files (see /usr/libexec/xora/convert-as).
# Nothing here runs in the background; each tool runs only while converting.
#   ImageMagick: photos to JPEG, PNG or PDF, and several photos into one PDF.
#   ffmpeg:      smaller videos for phones, music to MP3 or FLAC. Added only if
#                the base doesn't already ship one (Fedora's codec-safe build).
#   poppler-utils: text out of PDFs.
# Word and PDF from documents need LibreOffice, which is large, so it's an
# add-on; those menu items appear only once it's installed.
dnf5 -y install --setopt=install_weak_deps=False ImageMagick poppler-utils
command -v ffmpeg || dnf5 -y install --setopt=install_weak_deps=False ffmpeg-free
