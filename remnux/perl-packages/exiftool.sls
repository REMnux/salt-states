# Name: ExifTool
# Website: https://exiftool.org/
# Description: Tool to read from, write to, and edit EXIF metadata of various file types.
# Category: Examine Static Properties: General
# Author: Phil Harvey
# License: "This is free software; you can redistribute it and/or modify it under the same terms as Perl itself": https://exiftool.org/#license
# Notes: exiftool

{# exiftool.org publishes the current version and its checksums, and this state
   installs that version. These lookups run while Salt renders the state, so a
   failed fetch (a site outage, or a network that blocks it) would stop the whole
   install from compiling. The default backend reports a failed fetch as status 0
   instead of raising, and the state then installs the pinned fallback below,
   which SourceForge keeps. Update the pin now and then. #}
{% set fallback_version = '13.69' %}
{% set fallback_hash = '6426f72d4c1e4f5893f0d00da7b4131512c31722bed07fc15f189f50b2c9af36' %}
{% set version_query = salt['http.query']('https://exiftool.org/ver.txt', status=True, verify_ssl=True) %}
{% set hash_query = salt['http.query']('https://exiftool.org/checksums.txt', status=True, verify_ssl=True) %}
{% set ns = namespace(version=fallback_version, hash=fallback_hash) %}
{% if version_query.get('status') == 200 and hash_query.get('status') == 200 %}
{% set live_version = (version_query.get('body') or '').strip() %}
{% for line in (hash_query.get('body') or '').splitlines() %}
{% if live_version and 'SHA2-256(Image-ExifTool-' ~ live_version ~ '.tar.gz)' in line %}
{% set ns.version = live_version %}
{% set ns.hash = line.split()[-1].strip() %}
{% endif %}
{% endfor %}
{% endif %}
{% set version = ns.version %}

include:
  - remnux.packages.perl
  - remnux.packages.build-essential

remnux-perl-packages-exiftool-download:
  file.managed:
    - name: /usr/local/src/remnux/files/Image-ExifTool-{{ version }}.tar.gz
    - source: https://downloads.sourceforge.net/project/exiftool/Image-ExifTool-{{ version }}.tar.gz
    - source_hash: sha256={{ ns.hash }}
    - makedirs: True

remnux-perl-packages-exiftool-extract:
  archive.extracted:
    - name: /usr/local/src/remnux/exiftool
    - source: /usr/local/src/remnux/files/Image-ExifTool-{{ version }}.tar.gz
    - source_hash: sha256={{ ns.hash }}
    - enforce_toplevel: False
    - force: True
    - require:
      - file: remnux-perl-packages-exiftool-download

remnux-perl-packages-exiftool-build:
  cmd.run:
    - name: perl Makefile.PL
    - cwd: /usr/local/src/remnux/exiftool/Image-ExifTool-{{ version }}
    - require:
      - sls: remnux.packages.perl
      - sls: remnux.packages.build-essential

remnux-perl-packages-exiftool-install:
  cmd.run:
    - name: make install
    - cwd: /usr/local/src/remnux/exiftool/Image-ExifTool-{{ version }}
    - require:
      - cmd: remnux-perl-packages-exiftool-build

remnux-perl-packages-remove-exiftool-directory:
  file.absent:
    - name: /usr/local/src/remnux/exiftool
    - require:
      - cmd: remnux-perl-packages-exiftool-install

remnux-perl-packages-remove-exiftool-archive:
  file.absent:
    - name: /usr/local/src/remnux/files/Image-ExifTool-{{ version }}.tar.gz
    - require:
      - cmd: remnux-perl-packages-exiftool-install
