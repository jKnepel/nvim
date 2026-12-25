#!/usr/bin/env bash
# git-graph view for lazygit's "all branches log" (Status panel -> `a`).
# lazygit sets COLUMNS to the width of the main view; every line is fitted to it:
# graph + hash + refs + subject on the left (subject truncated with …),
# author + date right-aligned and dimmed.
sep=$'\x1f'
git-graph --style round --color always --wrap none \
    --format "%h%d %s${sep}%an, %as" "$@" |
    WIDTH="${COLUMNS:-120}" SEP="$sep" perl -CSD -ne '
        BEGIN { $w = $ENV{WIDTH}; $sep = $ENV{SEP}; }
        chomp;
        my ($left, $meta) = split /\Q$sep\E/, $_, 2;
        my $vis = sub { (my $t = shift) =~ s/\e\[[0-9;]*m//g; length $t };
        # cut an ANSI-colored string to $max visible chars, ending with …
        my $cut = sub {
            my ($s, $max) = @_;
            return $s if $vis->($s) <= $max;
            my ($out, $n) = ("", 0);
            for my $tok ($s =~ /(\e\[[0-9;]*m|.)/g) {
                if ($tok =~ /^\e/) { $out .= $tok; next }
                last if $n >= $max - 1;
                $out .= $tok; $n++;
            }
            return "$out\e[0m\x{2026}";
        };
        if (!defined $meta) { print $cut->($left, $w), "\n"; next }
        my $mlen = length $meta;
        my $room = $w - $mlen - 2;
        if ($room < 30) { print $cut->($left, $w), "\n"; next }   # too narrow: drop author/date
        $left = $cut->($left, $room);
        my $pad = $w - $vis->($left) - $mlen;
        print $left, " " x $pad, "\e[2m$meta\e[0m\n";
    '
