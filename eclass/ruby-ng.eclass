# Copyright 1999-2020 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2
# Macaroni rewrite (2026-12-16): EAPI 7 target (Macaroni Portage has no
# EAPI 8); ruby33/34 targets; per-impl scriptdir/shebang parity with
# python-utils-r1; dead test wrappers and legacy-EAPI branches dropped.
# Original authors credited above.

# @ECLASS: ruby-ng.eclass
# @MAINTAINER: Macaroni kit-fixups
# @AUTHOR: Macaroni (rewrite of Gentoo ruby-ng.eclass: flameeyes, a3li, graaff)
# @SUPPORTED_EAPIS: 7
# @BLURB: Install Ruby packages across multiple Ruby slots.
# @DESCRIPTION:
# Phase dispatcher over ruby target implementations. Ebuilds provide
# each_ruby_<phase> (run per selected target) and/or all_ruby_<phase>
# (run once in the shared 'all' environment); each runs before all.
# USE_RUBY must list targets before inherit; make.conf RUBY_TARGETS
# selects which targets actually run.

if [[ ! ${_RUBY_NG} ]]; then
_RUBY_NG=1

inherit estack multilib ruby-utils

EXPORT_FUNCTIONS src_unpack src_prepare src_configure src_compile src_test src_install pkg_setup

case ${EAPI} in
	7)
		S="${WORKDIR}"
		;;
	*)
		die "Unsupported EAPI=${EAPI} for ruby-ng.eclass"
		;;
esac

# ruby-utils stops at ruby32 while current trees run 3.3/3.4; extend the atom
# map here so ruby-utils stays the single source for older targets.
_ruby_impl_pn_slot() {
	case $1 in
		ruby33) echo "dev-lang/ruby:3.3" ;;
		ruby34) echo "dev-lang/ruby:3.4" ;;
		*) _ruby_implementation_depend "$1" ;;
	esac
}

ruby_implementation_depend() { _ruby_impl_pn_slot "$1"; }

# Ordered by preference. The old list topped out at ruby32 and fell back to
# ruby30, a slot no current tree ships.
_RUBY_IMPL_ORDER=(ruby34 ruby33 ruby32 ruby31 ruby30)
_RUBY_IMPL_BACKUP=ruby33

_ruby_get_all_impls() {
	local target implementation found=0
	for target in "${_RUBY_IMPL_ORDER[@]}"; do
		for implementation in ${USE_RUBY}; do
			if [[ "${implementation}" == "${target}" ]]; then
				echo "${target}"
				found=1
			fi
		done
	done
	if [[ ${found} -eq 0 ]]; then
		echo "${_RUBY_IMPL_BACKUP}"
	fi
}

# @FUNCTION: ruby_samelib
# @RETURN: use-flag string covering the current ruby implementations
ruby_samelib() {
	local res=
	for _ruby_implementation in $(_ruby_get_all_impls); do
		has -${_ruby_implementation} $@ || \
			res="${res}ruby_targets_${_ruby_implementation}(-)?,"
	done
	echo "[${res%,}]"
}

_ruby_atoms_samelib_generic() {
	eshopts_push -o noglob
	echo "RUBYTARGET? ("
	for token in $*; do
		case "${token}" in
			"||" | "(" | ")" | *"?" )
				echo "${token}" ;;
			*] )
				echo "${token%[*}[RUBYTARGET(-),${token/*[}" ;;
			* )
				echo "${token}[RUBYTARGET(-)]" ;;
		esac
	done
	echo ")"
	eshopts_pop
}

_ruby_atoms_samelib() {
	local atoms=$(_ruby_atoms_samelib_generic "$*")
	for _ruby_implementation in $(_ruby_get_all_impls); do
		echo "${atoms//RUBYTARGET/ruby_targets_${_ruby_implementation}}"
	done
}

# @FUNCTION: ruby_implementation_command
# @RETURN: path to the ruby binary for the given target name
ruby_implementation_command() {
	echo $(type -p "$1" 2>/dev/null)
}

# @FUNCTION: ruby_add_rdepend
# @USAGE: dependencies
# @DESCRIPTION:
# Add dependencies to RDEPEND conditioned on the active ruby targets; also
# added as BDEPEND under test? since the test phase executes them.
ruby_add_rdepend() {
	(( $# == 1 )) || die "single-argument depend syntax required in EAPI 7"
	local dependency=$(_ruby_atoms_samelib "$1")
	RDEPEND="${RDEPEND} ${dependency}"
	BDEPEND="${BDEPEND} test? ( ${dependency} )"
	if ! has test "${IUSE}"; then
		IUSE+=" test"
		RESTRICT+=" !test? ( test )"
	fi
}

# @FUNCTION: ruby_add_bdepend
# @USAGE: dependencies
ruby_add_bdepend() {
	(( $# == 1 )) || die "single-argument depend syntax required in EAPI 7"
	BDEPEND="${BDEPEND} $(_ruby_atoms_samelib "$1")"
}

# @FUNCTION: ruby_add_depend
# @USAGE: dependencies
ruby_add_depend() {
	(( $# == 1 )) || die "single-argument depend syntax required in EAPI 7"
	DEPEND="${DEPEND} $(_ruby_atoms_samelib "$1")"
}

ruby_get_use_implementations() {
	local i implementation
	for implementation in $(_ruby_get_all_impls); do
		use ruby_targets_${implementation} && i+=" ${implementation}"
	done
	echo $i
}

ruby_get_use_targets() {
	local t implementation
	for implementation in $(_ruby_get_all_impls); do
		t+=" ruby_targets_${implementation}"
	done
	echo $t
}

ruby_get_iuse() {
	local t
	for implementation in ${USE_RUBY}; do
		t+=" ruby_targets_${implementation}"
	done
	echo $t
}

# @FUNCTION: ruby_implementations_depend
# @RETURN: per-target dependency string for RUBY_OPTIONAL packages
ruby_implementations_depend() {
	local depend=
	for _ruby_implementation in $(_ruby_get_all_impls); do
		depend="${depend}${depend+ }ruby_targets_${_ruby_implementation}? ( $(ruby_implementation_depend ${_ruby_implementation}) )"
	done
	echo "${depend}"
}

IUSE+=" $(ruby_get_iuse)"
if [[ ${RUBY_OPTIONAL} != yes ]]; then
	DEPEND="${DEPEND} $(ruby_implementations_depend)"
	RDEPEND="${RDEPEND} $(ruby_implementations_depend)"
	BDEPEND="${BDEPEND} $(ruby_implementations_depend)"
	REQUIRED_USE+=" || ( $(ruby_get_use_targets) )"
fi

# @INTERNAL
# Run a command with S rooted at this target's (or 'all') environment copy.
_ruby_invoke_environment() {
	local old_S=${S} sub_S=my_WORKDIR
	[[ -z "${RUBY_S}" ]] && sub_S=${P} || sub_S=${RUBY_S}
	if [[ "${sub_S}" == *"*"* ]]; then
		pushd "${WORKDIR}/all" &>/dev/null || die
		sub_S=( ${sub_S} )
		(( ${#sub_S[@]} == 1 )) || die "RUBY_S glob expanded to ${#sub_S[@]} paths"
		popd &>/dev/null || die
	fi
	local environment=$1; shift
	my_WORKDIR="${WORKDIR}/${environment}"
	S="${my_WORKDIR}/${sub_S}"
	if [[ -d "${S}" ]]; then
		pushd "${S}" &>/dev/null || die
	elif [[ -d "${my_WORKDIR}" ]]; then
		pushd "${my_WORKDIR}" &>/dev/null || die
	else
		pushd "${WORKDIR}" &>/dev/null || die
	fi
	ebegin "Running ${_PHASE:-${EBUILD_PHASE}} phase for ${environment}"
	"$@"
	popd &>/dev/null || die
	S=${old_S}
}

_ruby_each_implementation() {
	local invoked=no
	for _ruby_implementation in $(_ruby_get_all_impls); do
		use ruby_targets_${_ruby_implementation} || continue
		RUBY=$(ruby_implementation_command ${_ruby_implementation})
		invoked=yes
		[[ -n "$1" ]] && _ruby_invoke_environment ${_ruby_implementation} "$@"
		unset RUBY
	done
	if [[ "${invoked}" == "no" ]]; then
		eerror "No compatible Ruby target selected; set RUBY_TARGETS in make.conf."
		eerror "Targets for this package: $(_ruby_get_all_impls)"
		die "No compatible Ruby target selected."
	fi
}

ruby-ng_pkg_setup() { _ruby_each_implementation; }

ruby-ng_src_unpack() {
	mkdir "${WORKDIR}/all"
	pushd "${WORKDIR}/all" &>/dev/null || die
	# unpack is all-or-nothing; there is no per-target unpack
	if type all_ruby_unpack &>/dev/null; then
		_ruby_invoke_environment all all_ruby_unpack
	else
		[[ -n ${A} ]] && unpack ${A}
	fi
	popd &>/dev/null || die
}

_ruby_apply_patches() {
	# EAPI 8 carries patches through PATCHES; a leftover RUBY_PATCHES is a
	# silent no-op trap, so refuse rather than ignore it.
	[[ -n ${RUBY_PATCHES[*]} ]] && die "RUBY_PATCHES is gone; use PATCHES (EAPI 8)"
	type all_ruby_prepare &>/dev/null && all_ruby_prepare
}

_ruby_source_copy() {
	# hardlinks keep per-target copies cheap
	cp -prlP all "${_ruby_implementation}" || die "copy of ${_ruby_implementation} env failed"
}

ruby-ng_src_prepare() {
	find . -name '._*' -delete
	_ruby_invoke_environment all default
	_ruby_invoke_environment all _ruby_apply_patches
	_PHASE="source copy" _ruby_each_implementation _ruby_source_copy
	type each_ruby_prepare &>/dev/null && _ruby_each_implementation each_ruby_prepare
}

ruby-ng_src_configure() {
	type each_ruby_configure &>/dev/null && _ruby_each_implementation each_ruby_configure
	type all_ruby_configure &>/dev/null && _ruby_invoke_environment all all_ruby_configure
}

ruby-ng_src_compile() {
	type each_ruby_compile &>/dev/null && _ruby_each_implementation each_ruby_compile
	type all_ruby_compile &>/dev/null && _ruby_invoke_environment all all_ruby_compile
}

ruby-ng_src_test() {
	type each_ruby_test &>/dev/null && _ruby_each_implementation each_ruby_test
	type all_ruby_test &>/dev/null && _ruby_invoke_environment all all_ruby_test
}

# @INTERNAL
# QA: extensions installed per target must link against that target's libruby,
# otherwise the slot swap silently breaks them.
_each_ruby_check_install() {
	local scancmd=scanelf
	[[ ${CHOST} == *-darwin ]] && scancmd=scanmacho
	local libruby_basename=$(ruby_rbconfig_value 'LIBRUBY_SO')
	local libruby_soname=$(basename $(${scancmd} -F "%S#F" -qS "${EPREFIX}/usr/$(get_libdir)/${libruby_basename}") 2>/dev/null)
	local sitelibdir=$(ruby_rbconfig_value 'sitelibdir')
	[[ -z ${libruby_soname} ]] && return 0
	${scancmd} -qnR "${D}${sitelibdir}" "${D}${sitelibdir/site_ruby/gems}" \
		| fgrep -v "${libruby_soname}" \
		| grep -E -v "${RUBY_QA_ALLOWED_LIBS}" \
		> "${T}/ruby-ng-${_ruby_implementation}-mislink.log"
	if [[ -s "${T}/ruby-ng-${_ruby_implementation}-mislink.log" ]]; then
		ewarn "Extensions for ${_ruby_implementation} missing links to ${libruby_soname}"
		ewarn $(< "${T}/ruby-ng-${_ruby_implementation}-mislink.log")
		die "Missing links to ${libruby_soname}"
	fi
}

ruby-ng_src_install() {
	type each_ruby_install &>/dev/null && _ruby_each_implementation each_ruby_install
	type all_ruby_install &>/dev/null && _ruby_invoke_environment all all_ruby_install
	_PHASE="check install" _ruby_each_implementation _each_ruby_check_install
}

# @FUNCTION: ruby_rbconfig_value
# @RETURN: value of an RbConfig::CONFIG entry for ${RUBY}
ruby_rbconfig_value() {
	echo $(${RUBY} -rrbconfig -e "puts RbConfig::CONFIG['$1']")
}

# @FUNCTION: ruby_get_scriptdir
# @RETURN: relative script/bin dir for ${RUBY} (python-utils-r1 parity)
ruby_get_scriptdir() {
	local bindir=$(ruby_rbconfig_value 'bindir')
	echo "${bindir#${EPREFIX}}"
}

# @FUNCTION: ruby_moduleinto
# @USAGE: dir
# @DESCRIPTION: direct subsequent doruby/ruby_doscript calls at a module dir
RUBY_MODULE_DIR=
ruby_moduleinto() { RUBY_MODULE_DIR=$1; }

# @FUNCTION: doruby
# @USAGE: file [file...]
# @DESCRIPTION: install files into the active target's sitelibdir (or module dir)
doruby() {
	[[ -z ${RUBY} ]] && die "\$RUBY is not set"
	local destdir=${RUBY_MODULE_DIR:-$(ruby_rbconfig_value 'sitelibdir')}
	insinto "${destdir#${EPREFIX}}"
	insopts -m 0644
	doins "$@" || die "failed to install $@"
	RUBY_MODULE_DIR=
}

# @FUNCTION: ruby_doscript
# @USAGE: file [file...]
# @DESCRIPTION: install executable scripts into the target's script dir
ruby_doscript() {
	[[ -z ${RUBY} ]] && die "\$RUBY is not set"
	insinto "$(ruby_get_scriptdir)"
	insopts -m 0755
	doins "$@" || die "failed to install scripts $@"
}

# @FUNCTION: ruby_fix_shebang
# @USAGE: file [file...]
# @DESCRIPTION: rewrite shebangs to the active ruby (python-utils-r1 parity)
ruby_fix_shebang() {
	[[ -z ${RUBY} ]] && die "\$RUBY is not set"
	local f
	for f in "$@"; do
		sed -i "1s|^#!.*|#!${RUBY}|" "${D}/${f}" || die "shebang fix failed for ${f}"
	done
}

ruby_get_libruby() {
	${RUBY} -rrbconfig -e 'puts File.join(RbConfig::CONFIG["libdir"], RbConfig::CONFIG["LIBRUBY"])'
}

ruby_get_hdrdir() {
	local rubyhdrdir=$(ruby_rbconfig_value 'rubyhdrdir')
	[[ "${rubyhdrdir}" == "nil" ]] && rubyhdrdir=$(ruby_rbconfig_value 'archdir')
	echo "${rubyhdrdir}"
}

ruby_get_version() {
	local ruby=${RUBY:-$(type -p ruby 2>/dev/null)}
	echo $(${ruby} -e 'puts RUBY_VERSION')
}

ruby_get_implementation() {
	local ruby=${RUBY:-$(type -p ruby 2>/dev/null)}
	case $(${ruby} --version) in
		*rubinius*) echo "rbx" ;;
		*jruby*) echo "jruby" ;;
		*) echo "mri" ;;
	esac
}

fi