#!/usr/bin/env bash
# Сборка x86_64-пакета игры для эмулятора ОС Аврора.
#
# Полный цикл (PLAN.md §2.4 и §4.3):
#   1. релизный шаблон движка auroraos_release.x86_64;
#   2. экспорт PCK проекта через Aurora-редактор Godot;
#   3. дерево RPM (usr/bin, /usr/share/<pkg>, .desktop, иконки) и .spec;
#   4. rpmbuild в сборочном окружении SDK.
#
# Поддерживаются три варианта SDK:
#   sfdk      — новый SDK: `sfdk engine exec sb2 -t <target> ...`;
#   host      — классический sb2 из PATH;
#   docker    — Aurora SDK 5.2.x: образ build-tools содержит нативный rootfs
#               Авроры (gcc, wayland-scanner, rpmbuild), а `tools/run` даёт
#               доступ к нему через Docker. Шаблон собирается ИМЕННО в образе,
#               чтобы бинарник линковался с glibc Авроры, а не с хостовой.
#
# Переменные окружения:
#   X86_64_TARGET=...      конкретный sb2-таргет (иначе автоопределение)
#   SFDK=...               путь к sfdk
#   AURORA_BUILD_IMAGE=... Docker-образ build-tools
#   AURORA_WORKSPACE=...   каталог исходников движка (~/AuroraProjects)
#   GODOT_BIN=...          Aurora-редактор Godot
#   JOBS=N                 параллельная сборка (по умолчанию 6)
#   SKIP_TEMPLATE=1        не собирать шаблон (использовать готовый)
#   FORCE_TEMPLATE=1       пересобрать шаблон даже при наличии
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

GODOT_BIN="${GODOT_BIN:-$ROOT/utilities/Godot_v4.7.2-auroraos1_linux.x86_64}"
TEMPLATE="${TEMPLATE:-$ROOT/utilities/auroraos_release.x86_64}"
BUILD="$ROOT/build"
REPO_URL="https://github.com/savegame/godot.git"
REPO_TAG="4.7.2-auroraos1"
WORKSPACE="${AURORA_WORKSPACE:-$HOME/AuroraProjects}"
EXTRA="$WORKSPACE/extra"
JOBS="${JOBS:-6}"
CONTAINER="${AURORA_BUILD_CONTAINER:-aurora-godot-build}"

SFDK="${SFDK:-}"
if [[ -z "$SFDK" ]]; then
	if command -v sfdk >/dev/null 2>&1; then
		SFDK="$(command -v sfdk)"
	elif [[ -x "$HOME/AuroraOS/bin/sfdk" ]]; then
		SFDK="$HOME/AuroraOS/bin/sfdk"
	fi
fi

SDK_VERSION_DIR="$(ls -d "$HOME"/AuroraOS/sdk/[0-9]* 2>/dev/null | sort -V | tail -1 || true)"
SDK_TOOLS="${SDK_VERSION_DIR:+$SDK_VERSION_DIR/tools}"
TARGET_SYSROOT="${SDK_VERSION_DIR:+$SDK_VERSION_DIR/targets/x86_64-meego-linux-gnu}"
BUILD_IMAGE="${AURORA_BUILD_IMAGE:-aurora-build-tools-deus:5.2.1.200}"

log()  { printf '[build] %s\n' "$*"; }
warn() { printf '[build] WARNING: %s\n' "$*" >&2; }
die()  { printf '[build] ERROR: %s\n' "$*" >&2; exit 1; }

# ---------------------------------------------------------------- параметры
preset_value() { # preset_value <key>
	sed -n "s|^$1=\"\\(.*\\)\"\$|\\1|p" export_presets.cfg | head -1
}

ORG="$(preset_value 'package/organization')"
NAME="$(preset_value 'package/name')"
VERSION="$(preset_value 'package/version')"
RELEASE="$(sed -n 's/^package\/release=\([0-9]\+\)$/\1/p' export_presets.cfg | head -1)"

[[ -n "$ORG" ]]     || die "package/organization пуст в export_presets.cfg"
[[ -n "$NAME" ]]    || die "package/name пуст в export_presets.cfg"
[[ -n "$VERSION" ]] || die "package/version пуст в export_presets.cfg"
RELEASE="${RELEASE:-1}"
PKG="$ORG.$NAME"
LIBDIR_IN_PACKAGE="/usr/share/$PKG/lib"

log "пакет: $PKG, версия $VERSION-$RELEASE"

# ------------------------------------------------------------------- режим SDK
MODE="none"
TARGET="${X86_64_TARGET:-}"
TARGETS=""

detect_mode() {
	if [[ -n "$SFDK" ]]; then
		TARGETS="$("$SFDK" engine exec sb2-config -l 2>/dev/null || true)"
		if grep -qE '^AuroraOS-.*x86_64' <<<"$TARGETS"; then MODE="sfdk"; return; fi
	fi
	if command -v sb2-config >/dev/null 2>&1; then
		TARGETS="$(sb2-config -l 2>/dev/null || true)"
		if grep -qE '^AuroraOS-.*x86_64' <<<"$TARGETS"; then MODE="host"; return; fi
	fi
	if command -v docker >/dev/null 2>&1 && docker image inspect "$BUILD_IMAGE" >/dev/null 2>&1; then
		MODE="docker"
		return
	fi
	MODE="none"
}

detect_mode
if [[ -z "$TARGET" && ( "$MODE" == "sfdk" || "$MODE" == "host" ) ]]; then
	TARGET="$(grep -E '^AuroraOS-.*x86_64.*\.default$' <<<"$TARGETS" | head -1 || true)"
	[[ -n "$TARGET" ]] || TARGET="$(grep -E '^AuroraOS-.*x86_64' <<<"$TARGETS" | head -1 || true)"
fi

case "$MODE" in
	sfdk|host) log "SDK: $MODE, таргет: $TARGET" ;;
	docker)    log "SDK: docker-образ $BUILD_IMAGE (нативный rootfs Авроры)" ;;
	*)         warn "сборочное окружение Aurora SDK не найдено" ;;
esac

run_in_target() {
	case "$MODE" in
		sfdk) "$SFDK" engine exec sb2 -t "$TARGET" "$@" ;;
		host) sb2 -t "$TARGET" "$@" ;;
		*) return 127 ;;
	esac
}

# ------------------------------------------------------ путь docker-сборки
prepare_extra() {
	mkdir -p "$EXTRA/include" "$EXTRA/pkgconfig" "$EXTRA/scons"
	if [[ ! -f "$EXTRA/include/xkbcommon/xkbcommon.h" ]]; then
		log "готовлю заголовки xkbcommon 1.3.1 (в образе нет -devel)"
		local tmp; tmp="$(mktemp -d)"
		curl -fsSL "https://github.com/xkbcommon/libxkbcommon/archive/refs/tags/xkbcommon-1.3.1.tar.gz" \
			| tar xz -C "$tmp"
		cp -r "$tmp/libxkbcommon-xkbcommon-1.3.1/include/xkbcommon" "$EXTRA/include/"
		rm -rf "$tmp"
	fi
	if [[ ! -f "$EXTRA/pkgconfig/xkbcommon.pc" ]]; then
		cat > "$EXTRA/pkgconfig/xkbcommon.pc" <<'PC'
prefix=/usr
exec_prefix=${prefix}
libdir=/usr/lib64
includedir=${prefix}/include

Name: xkbcommon
Description: XKB API common to servers and clients
Version: 1.3.1
Libs: -L${libdir} -lxkbcommon
Cflags: -I${includedir}
PC
	fi
	if [[ ! -d "$EXTRA/scons/SCons" ]]; then
		log "готовлю SCons для образа (в образе нет scons)"
		local wheel
		python3 -m pip download scons --no-deps -d "$EXTRA" >/dev/null
		wheel="$(ls "$EXTRA"/scons-*.whl | head -1)"
		python3 -m zipfile -e "$wheel" "$EXTRA/scons"
		rm -f "$wheel"
	fi
	cat > "$EXTRA/scons-run.py" <<'PY'
#!/usr/bin/env python3
import sys
sys.path.insert(0, "/opt/extra/scons")
import SCons.Script
sys.exit(SCons.Script.main())
PY
}

build_template_docker() {
	prepare_extra
	local src="$WORKSPACE/godot-$REPO_TAG"
	mkdir -p "$WORKSPACE"
	if [[ ! -d "$src/.git" ]]; then
		log "клонирую $REPO_URL ($REPO_TAG) в $src"
		git clone --depth 1 --branch "$REPO_TAG" "$REPO_URL" "$src"
	fi

	docker rm -f "$CONTAINER" >/dev/null 2>&1 || true
	log "запускаю контейнер $BUILD_IMAGE"
	docker run -d --name "$CONTAINER" \
		-v "$src:/src" -v "$EXTRA:/opt/extra:ro" -w /src \
		"$BUILD_IMAGE" sleep infinity >/dev/null

	log "ставлю xkbcommon в rootfs контейнера"
	docker exec "$CONTAINER" bash -lc '
		set -e
		cp -r /opt/extra/include/xkbcommon /usr/include/
		ln -sf libxkbcommon.so.0.0.0 /usr/lib64/libxkbcommon.so
		cp /opt/extra/pkgconfig/xkbcommon.pc /usr/lib64/pkgconfig/
		pkg-config --modversion xkbcommon wayland-client wayland-egl wayland-cursor egl glesv2 glib-2.0 libpulse >/dev/null
	'

	log "собираю шаблон в контейнере (-j$JOBS), это долго…"
	docker exec "$CONTAINER" bash -lc "cd /src && python3 /opt/extra/scons-run.py \
		platform=linuxbsd arch=x86_64 target=template_release auroraos=yes \
		use_sowrap=no udev=no speechd=no fontconfig=no accesskit=no openxr=no \
		disable_path_overrides=no optimize=size debug_symbols=no -j$JOBS"

	local out="$src/bin/godot.linuxbsd.template_release.x86_64"
	[[ -f "$out" ]] || die "scons завершился, но $out не найден"
	install -m 0755 "$out" "$TEMPLATE"
	docker rm -f "$CONTAINER" >/dev/null 2>&1 || true
	log "шаблон установлен: $TEMPLATE ($(du -h "$TEMPLATE" | cut -f1))"
}

build_template() {
	local src="$WORKSPACE/godot-$REPO_TAG"
	case "$MODE" in
		sfdk|host)
			command -v git >/dev/null 2>&1 || die "git не найден"
			mkdir -p "$WORKSPACE"
			if [[ ! -d "$src/.git" ]]; then
				log "клонирую $REPO_URL ($REPO_TAG) в $src"
				git clone --depth 1 --branch "$REPO_TAG" "$REPO_URL" "$src"
			fi
			log "собираю шаблон в таргете $TARGET (-j$JOBS)"
			(cd "$src" && run_in_target python3 tools/scons/scripts/scons.py \
				platform=linuxbsd arch=x86_64 target=template_release auroraos=yes \
				use_sowrap=no udev=no speechd=no fontconfig=no accesskit=no openxr=no \
				disable_path_overrides=no optimize=size debug_symbols=no -j"$JOBS")
			install -m 0755 "$src/bin/godot.linuxbsd.template_release.x86_64" "$TEMPLATE"
			;;
		docker) build_template_docker ;;
		*) die "сборка шаблона невозможна без сборочного окружения SDK" ;;
	esac
	log "шаблон: $TEMPLATE ($(du -h "$TEMPLATE" | cut -f1))"
}

# --------------------------------------------------------- проверка Wayland
verify_no_x11() { # verify_no_x11 <binary>
	local bin="$1" bad=""
	[[ -f "$bin" ]] || { warn "нет файла $bin"; return 1; }
	bad="$(readelf -d "$bin" 2>/dev/null | grep -Ei 'libX11|libxcb|libdecor|libXext' || true)"
	if [[ -n "$bad" ]]; then
		warn "бинарник линкуется с X11:"; printf '%s\n' "$bad" >&2; return 1
	fi
	if command -v ldd >/dev/null 2>&1; then
		# ldd на хосте раскрывает транзитивные зависимости против хостовых
		# библиотек (libpulse тянет libX11), поэтом X11 проверяем только по
		# прямым NEEDED, а ldd — на нерешённые зависимости.
		if ldd "$bin" 2>/dev/null | grep -q "not found"; then
			warn "ldd: есть нерешённые зависимости (чужая glibc/окружение)"
		fi
	fi
	log "X11/libdecor нет; Wayland/EGL:"
	readelf -d "$bin" 2>/dev/null | grep -Ei 'wayland|libEGL' | sed 's/^/  /' || true
}

if [[ "${SKIP_TEMPLATE:-0}" != "1" ]]; then
	if [[ -f "$TEMPLATE" && "${FORCE_TEMPLATE:-0}" != "1" ]]; then
		log "шаблон уже есть: $TEMPLATE ($(du -h "$TEMPLATE" | cut -f1))"
	else
		build_template
	fi
else
	log "SKIP_TEMPLATE=1 — шаблон не собирается"
fi

if [[ -f "$TEMPLATE" ]]; then
	verify_no_x11 "$TEMPLATE" || die "шаблон не прошёл проверку Wayland-only"
else
	warn "шаблон отсутствует — RPM не будет собран"
fi

# --------------------------------------------------------------- PCK проекта
mkdir -p "$BUILD"
: > "$BUILD/.gdignore"   # артефакты сборки не должны попадать в PCK
find "$BUILD" -name "*.import" -delete 2>/dev/null || true
[[ -x "$GODOT_BIN" ]] || die "редактор Godot не найден: $GODOT_BIN"
log "экспорт PCK: $BUILD/$PKG.pck"
"$GODOT_BIN" --headless --path "$ROOT" --export-pack "AuroraOS" "$BUILD/$PKG.pck"
[[ -f "$BUILD/$PKG.pck" ]] || die "PCK не создан"
log "PCK: $(du -h "$BUILD/$PKG.pck" | cut -f1)"

# ------------------------------------------------------------- дерево RPM
RPMBUILD="$BUILD/rpmbuild"
rm -rf "$RPMBUILD"
mkdir -p "$RPMBUILD/SPECS" "$RPMBUILD/RPMS" \
	"$RPMBUILD/files/usr/bin" \
	"$RPMBUILD/files/usr/share/$PKG/lib" \
	"$RPMBUILD/files/usr/share/applications"

install -m 0755 "$TEMPLATE" "$RPMBUILD/files/usr/bin/$PKG"
install -m 0644 "$BUILD/$PKG.pck" "$RPMBUILD/files/usr/share/$PKG/$PKG.pck"

# libxkbcommon: в образе нет symlink/дева, но есть рантайм-библиотека.
copy_xkbcommon() {
	local dst="$RPMBUILD/files/usr/share/$PKG/lib"
	if [[ -n "$TARGET_SYSROOT" ]] && compgen -G "$TARGET_SYSROOT/usr/lib64/libxkbcommon.so.0*" >/dev/null; then
		cp -a "$TARGET_SYSROOT"/usr/lib64/libxkbcommon.so.0* "$dst/"
		log "libxkbcommon взята из sysroot"
	else
		command -v docker >/dev/null 2>&1 || die "нет libxkbcommon ни в sysroot, ни в docker"
		log "копирую libxkbcommon.so.0 из образа $BUILD_IMAGE"
		docker run --rm -v "$dst:/out" --entrypoint /bin/bash "$BUILD_IMAGE" -lc \
			'cp -a /usr/lib64/libxkbcommon.so.0* /out/' || die "не удалось скопировать libxkbcommon"
	fi
	ln -sf libxkbcommon.so.0.0.0 "$dst/libxkbcommon.so.0" 2>/dev/null || true
}
copy_xkbcommon

# RPATH правим на хосте: в образе build-tools нет patchelf.
command -v patchelf >/dev/null 2>&1 || die "нужен хостовый patchelf"
patchelf --force-rpath --set-rpath "$LIBDIR_IN_PACKAGE" "$RPMBUILD/files/usr/bin/$PKG"
log "RPATH: $(patchelf --print-rpath "$RPMBUILD/files/usr/bin/$PKG")"

for size in 86 108 128 172; do
	icon="icons/$size.png"
	if [[ ! -f "$icon" ]]; then
		[[ -f icon.svg ]] || die "нет ни $icon, ни icon.svg"
		command -v magick >/dev/null 2>&1 || die "нет magick для генерации иконок"
		magick -background none icon.svg -resize "${size}x${size}" \
			-gravity center -extent "${size}x${size}" "$icon"
	fi
	mkdir -p "$RPMBUILD/files/usr/share/icons/hicolor/${size}x${size}/apps"
	install -m 0644 "$icon" "$RPMBUILD/files/usr/share/icons/hicolor/${size}x${size}/apps/$PKG.png"
done

cat > "$RPMBUILD/files/usr/share/applications/$PKG.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=Допуск
Name[ru]=Допуск
Comment=Ночная смена оператора грузового лифта
Icon=$PKG
Exec=$PKG --main-pack /usr/share/$PKG/$PKG.pck --display-driver wayland --rendering-driver opengl3
X-Nemo-Application-Type=no-invoker
Categories=Game
Terminal=false

[X-Application]
Permissions=Audio
OrganizationName=$ORG
ApplicationName=$NAME

[X-Aurora-Application]
Orientation=Landscape
IconMode=Scale
DESKTOP
chmod 0644 "$RPMBUILD/files/usr/share/applications/$PKG.desktop"

# patchelf в %install не нужен: RPATH и libxkbcommon подготовлены заранее.
cat > "$RPMBUILD/SPECS/$PKG.spec" <<SPEC
Name:           $PKG
Summary:        Допуск — смена оператора грузового лифта
Version:        $VERSION
Release:        $RELEASE
License:        Proprietary
Group:          Amusements/Games

%define __requires_exclude ^libxkbcommon.*$
%define __provides_exclude_from ^%{_datadir}/%{name}/lib/.*\\.so.*$
%define debug_package %{nil}

%description
Ночная смена оператора грузового лифта: сверить груз с заявкой и правилами,
принять решение и закрыть смену.

%install
cp -a %{_topdir}/files/. %{buildroot}/

%files
%defattr(644,root,root,755)
%attr(755,root,root) %{_bindir}/%{name}
%{_datadir}/%{name}
%{_datadir}/applications/%{name}.desktop
%{_datadir}/icons/hicolor/86x86/apps/%{name}.png
%{_datadir}/icons/hicolor/108x108/apps/%{name}.png
%{_datadir}/icons/hicolor/128x128/apps/%{name}.png
%{_datadir}/icons/hicolor/172x172/apps/%{name}.png
SPEC

log "дерево RPM готово: $RPMBUILD/files"
log "  $(find "$RPMBUILD/files" -type f | wc -l) файлов, spec: $RPMBUILD/SPECS/$PKG.spec"

# ---------------------------------------------------------------- rpmbuild
if [[ ! -f "$TEMPLATE" ]]; then
	warn "нет шаблона — rpmbuild пропущен"
	exit 0
fi

case "$MODE" in
	sfdk|host)
		log "rpmbuild в таргете $TARGET"
		run_in_target rpmbuild --define "_topdir $RPMBUILD" -bb "$RPMBUILD/SPECS/$PKG.spec"
		;;
	docker)
		[[ -x "$SDK_TOOLS/run" ]] || die "нет $SDK_TOOLS/run"
		# tools/run склеивает аргументы и теряет кавычки вокруг
		# --define "_topdir ...", поэтому команду запускаем скриптом.
		cat > "$RPMBUILD/rpmbuild.sh" <<RPMSCRIPT
#!/bin/bash
set -e
exec rpmbuild --target x86_64-meego-linux-gnu \\
	--define "_topdir /workspace/build/rpmbuild" \\
	-bb "/workspace/build/rpmbuild/SPECS/$PKG.spec"
RPMSCRIPT
		chmod +x "$RPMBUILD/rpmbuild.sh"
		log "rpmbuild в образе $BUILD_IMAGE (tools/run)"
		WORKSPACE_DIR="$ROOT" "$SDK_TOOLS/run" \
			bash "/workspace/build/rpmbuild/rpmbuild.sh"
		;;
	*)
		warn "нет сборочного окружения — rpmbuild пропущен"
		exit 0
		;;
esac

RPM_PATH="$(find "$RPMBUILD/RPMS" -name "*.rpm" | head -1 || true)"
[[ -n "$RPM_PATH" ]] || die "rpm не найден в $RPMBUILD/RPMS"
log "готово: $RPM_PATH ($(du -h "$RPM_PATH" | cut -f1))"
if command -v rpm >/dev/null 2>&1; then
	log "содержимое пакета:"
	rpm -qlp "$RPM_PATH" | sed 's/^/  /'
fi
