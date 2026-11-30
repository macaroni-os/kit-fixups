# Copyright 1999-2020 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

# @ECLASS: ruby-utils.eclass
# @MAINTAINER:
# Ruby team <ruby@gentoo.org>
# @AUTHOR:
# Author: Hans de Graaff <graaff@gentoo.org>
# @BLURB: An eclass for supporting ruby scripts and bindings in non-ruby packages
# @DESCRIPTION:
# The ruby-utils eclass is designed to allow an easier installation of
# Ruby scripts and bindings for non-ruby packages.
#
# This eclass does not set any metadata variables nor export any phase
# functions. It can be inherited safely.


if [[ ! ${_RUBY_UTILS} ]]; then


_ruby_implementation_depend() {
	local rubypn=
	local rubyslot=

	case $1 in
		ruby18)
			rubypn="dev-lang/ruby"
			rubyslot=":1.8"
			;;
		ruby19)
			rubypn="dev-lang/ruby"
			rubyslot=":1.9"
			;;
		ruby20)
			rubypn="dev-lang/ruby"
			rubyslot=":2.0"
			;;
		ruby21)
			rubypn="dev-lang/ruby"
			rubyslot=":2.1"
			;;
		ruby22)
			rubypn="dev-lang/ruby"
			rubyslot=":2.2"
			;;
		ruby23)
			rubypn="dev-lang/ruby"
			rubyslot=":2.3"
			;;
		ruby24)
			rubypn="dev-lang/ruby"
			rubyslot=":2.4"
			;;
		ruby25)
			rubypn="dev-lang/ruby"
			rubyslot=":2.5"
			;;
		ruby26)
			rubypn="dev-lang/ruby"
			rubyslot=":2.6"
			;;
		ruby27)
			rubypn="dev-lang/ruby"
			rubyslot=":2.7"
			;;
		ruby30)
			rubypn="dev-lang/ruby"
			rubyslot=":3.0"
			;;
		ruby31)
			rubypn="dev-lang/ruby"
			rubyslot=":3.1"
			;;
		ruby32)
			rubypn="dev-lang/ruby"
			rubyslot=":3.2"
			;;
		ruby33)
			rubypn="dev-lang/ruby"
			rubyslot=":3.3"
			;;
		ruby34)
			rubypn="dev-lang/ruby"
			rubyslot=":3.4"
			;;
		ree18)
			rubypn="dev-lang/ruby-enterprise"
			rubyslot=":1.8"
			;;
		jruby)
			rubypn="dev-java/jruby"
			rubyslot=""
			;;
		rbx)
			rubypn="dev-lang/rubinius"
			rubyslot=""
			;;
		*) die "$1: unknown Ruby implementation"
	esac

	echo "$2${rubypn}$3${rubyslot}"
}



_RUBY_ALL_IMPLS="ruby34 ruby33 ruby32 ruby31 ruby30 ruby27"

# @ECLASS-VARIABLE: RUBY3_TARGETS
# @INTERNAL
# @DESCRIPTION:
# The Ruby 3 implementations supported by the mark tree. ruby3+ is
# resolved against this list and filtered, so the ebuild metadata only
# exposes implementations that the tree can actually provide.
RUBY3_TARGETS="${RUBY3_TARGETS:-ruby31 ruby33 ruby34}"

# @FUNCTION: _ruby_expand_use_ruby
# @INTERNAL
# @DESCRIPTION:
# Expand the ruby3+ and ruby3_<minor>+ meta targets accepted in USE_RUBY
# into the concrete implementations from RUBY3_TARGETS, then filter the
# result against the supported list. This mirrors the python3+ handling
# of python-utils-r1.
_ruby_expand_use_ruby() {
	local t min u res= out=

	for t in ${USE_RUBY:-ruby3+}; do
		case "${t}" in
			ruby3+)
				for u in ${_RUBY_ALL_IMPLS}; do
					[[ ${u} == ruby3* ]] && res+=" ${u}"
				done
				;;
			ruby3_*+)
				min="${t#ruby3_}"
				min="${min%+}"
				for u in ${_RUBY_ALL_IMPLS}; do
					[[ ${u} == ruby3* ]] || continue
					[[ ${u#ruby3_} -ge ${min} ]] 2>/dev/null && res+=" ${u}"
				done
				;;
			*)
				res+=" ${t}"
				;;
		esac
	done

	# Keep the supported targets only and drop duplicates.
	for u in ${res}; do
		has "${u}" ${RUBY3_TARGETS} || continue
		has "${u}" ${out} || out+=" ${u}"
	done
	USE_RUBY="${out# }"
}

_RUBY_UTILS=1
fi
