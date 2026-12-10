# Dotfiles: link home/ (and home/<os>/ on that OS) into $HOME. Runs before
# anything is installed, so installers find linked directories, not new ones.
# shellcheck shell=bash

component_links_install() { link_apply; }

component_links_update() { link_apply; }

component_links_check() { link_check; }
