state_dir="$state_home/hypr"
state_file="$state_dir/wallpaper"
wal_dir="$cache_home/wal"

list_wallpapers() {
  local file
  [[ -n "$pictures" ]] || return 0
  while IFS= read -r -d '' file; do
    case "$file" in
      *$'\n'*|*$'\r'*|*$'\x1f'*) continue ;;
    esac
    printf '%s\0' "$file"
  done < <(
    find -P "$pictures" -xdev -type f -readable \( \
      -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o \
      -iname '*.webp' -o -iname '*.jxl' \
    \) -print0 | LC_ALL=C sort -z
  )
}

resolve_wallpaper() {
  local file=$1
  [[ -n "$pictures" && -n "$file" ]] || return 1
  [[ "$file" == /* ]] || file="$PWD/$file"
  file=$(realpath -ms -- "$file")
  [[ "$file" == "$pictures/"* ]] || return 1
  file=$(realpath -e -- "$file") || return 1
  [[ "$file" == "$pictures/"* && -f "$file" && -r "$file" ]] || return 1
  case "${file,,}" in
    *.jpg|*.jpeg|*.png|*.webp|*.jxl) printf '%s\n' "$file" ;;
    *) return 1 ;;
  esac
}

saved_wallpaper() {
  local file=''
  if [[ -r "$state_file" ]]; then
    IFS= read -r file < "$state_file" || true
  fi
  resolve_wallpaper "$file"
}

pick_wallpaper() {
  local current file index rows highlight=0
  local -a images
  mapfile -d '' -t images < <(list_wallpapers)
  if (( ${#images[@]} == 0 )); then
    notify-send 'Обои' 'В папке Pictures нет поддерживаемых изображений.'
    return 0
  fi

  current=$(saved_wallpaper) || current=''
  for index in "${!images[@]}"; do
    if [[ "${images[index]}" == "$current" ]]; then
      highlight=$index
      break
    fi
  done
  rows=$(( (${#images[@]} + 2) / 3 ))
  if (( rows > 3 )); then rows=3; fi

  if ! index=$(
    for file in "${images[@]}"; do
      printf '%s\0icon\x1fthumbnail://%s\n' "${file#"$pictures/"}" "$file"
    done | XDG_DATA_DIRS="$thumbnail_data:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}" \
      rofi -dmenu -i -no-custom -show-icons -format i -p 'Обои' \
        -selected-row "$highlight" -theme "$config_home/rofi/themes/wallpaper-grid.rasi" \
        -theme-str "listview { lines: $rows; }"
  ); then
    return 0
  fi

  if [[ "$index" =~ ^[0-9]+$ ]] && (( index < ${#images[@]} )); then
    printf '%s\n' "${images[index]}"
  fi
}

palette_ready() {
  local name
  for name in colors.json colors-waybar.css colors-rofi-dark.rasi colors-hyprland.conf \
      colors-rofi-glass.rasi colors-mako colors-kitty.conf; do
    [[ -s "$wal_dir/$name" ]] || return 1
  done
  jq -e '.special.background and .special.foreground and .colors.color5' \
    "$wal_dir/colors.json" >/dev/null 2>&1
}

update_palette() {
  local wallpaper=$1
  shift
  if palette_ready; then
    if [[ -z "$wallpaper" ]] || jq -e --arg wallpaper "$wallpaper" \
      '.wallpaper == $wallpaper' "$wal_dir/colors.json" >/dev/null; then
      return 0
    fi
  fi

  mkdir -p -- "$wal_dir"
  if [[ -n "$wallpaper" ]]; then
    XDG_CACHE_HOME="$cache_home" wal -i "$wallpaper" -n -q "$@"
  else
    XDG_CACHE_HOME="$cache_home" wal --theme base16-onedark -n -q "$@"
  fi
  palette_changed=true
}

write_theme() {
  local target=$1 temporary
  shift
  if ! mkdir -p -- "${target%/*}" || ! temporary=$(mktemp -- "$target.tmp.XXXXXX"); then
    printf 'Cannot prepare theme file: %s\n' "$target" >&2
    return 1
  fi
  if "$@" > "$temporary"; then
    if cmp -s -- "$temporary" "$target"; then
      rm -f -- "$temporary" && return 0
    elif mv -fT -- "$temporary" "$target"; then
      return 0
    fi
  fi
  rm -f -- "$temporary"
  printf 'Cannot update theme file: %s\n' "$target" >&2
  return 1
}

update_app_themes() {
  local colors="$wal_dir/colors.json"

  write_theme "$firefox_chrome/pywal-glass.css" \
    jq -er '":root { --pywal-glass-background: " + .special.background + "99; }"' "$colors" || true

  write_theme "$config_home/gtk-4.0/pywal-nautilus.css" jq -er '
    "@define-color pywal_bg " + .special.background + ";\n" +
    "@define-color pywal_fg " + .special.foreground + ";\n" +
    "@define-color pywal_surface " + .colors.color0 + ";\n" +
    "@define-color pywal_accent " + .colors.color5 + ";"
  ' "$colors" || true

  write_theme "$config_home/zed/themes/pywal-glass.json" \
    jq -e --slurpfile wal "$colors" -f "$zed_theme_filter" "$zed_theme_base" || true

  if ! "$vscode_theme_update" "$@"; then
    printf '%s\n' 'VS Code palette update skipped. It will be retried on restore or the next wallpaper selection.' >&2
  fi
}

apply_wallpaper() {
  local wallpaper=$1 attempts=$2 reply=''
  while (( attempts > 0 )); do
    if reply=$(hyprctl hyprpaper wallpaper ",$wallpaper" 2>&1) && [[ -z "$reply" || "$reply" == ok ]]; then
      return 0
    fi
    attempts=$((attempts - 1))
    if (( attempts > 0 )); then sleep 0.1; fi
  done
  if [[ -n "$reply" ]]; then printf '%s\n' "$reply" >&2; fi
  return 1
}

pictures=$(realpath -e -- "$wallpaper_root" 2>/dev/null) || pictures=''
if [[ ! -d "$pictures" ]]; then pictures=''; fi
mode=${1:---restore}
case "$mode" in
  --pick)
    chosen=$(pick_wallpaper)
    [[ -n "$chosen" ]] || exit 0
    ;;
  --restore|--initialize)
    chosen=''
    ;;
  *)
    chosen=$mode
    mode=--apply
    ;;
esac

# A picker can be open during login or activation. Only serialize the writes.
mkdir -p -- "$state_dir"
exec {lock}>"$state_dir/wallpaper.lock"
flock "$lock"

case "$mode" in
  --restore|--initialize)
    if ! wallpaper=$(saved_wallpaper); then
      IFS= read -r -d '' wallpaper < <(list_wallpapers) || wallpaper=''
    fi
    ;;
  *)
    if ! wallpaper=$(resolve_wallpaper "$chosen"); then
      notify-send 'Обои' 'Выбери изображение из папки Pictures.'
      exit 1
    fi
    ;;
esac

palette_changed=false
if [[ "$mode" == --initialize ]]; then
  update_palette "$wallpaper" -s -t
  update_app_themes --initialize
  exit 0
fi
[[ -n "$wallpaper" ]] || exit 0

attempts=1
if [[ "$mode" == --restore ]]; then attempts=50; fi
if ! apply_wallpaper "$wallpaper" "$attempts"; then
  if [[ "$mode" != --restore ]]; then
    notify-send 'Обои' 'Hyprpaper не смог применить выбранное изображение.'
  fi
  exit 1
fi

printf '%s\n' "$wallpaper" > "$state_file.tmp"
mv -f -- "$state_file.tmp" "$state_file"
update_palette "$wallpaper"
update_app_themes
if [[ "$palette_changed" == true ]]; then
  makoctl reload >/dev/null 2>&1 || true
  hyprctl reload >/dev/null 2>&1 || true
  systemctl --user --no-block try-restart waybar.service >/dev/null 2>&1 || true
fi
if [[ "$mode" != --restore ]]; then
  notify-send 'Обои обновлены' "${wallpaper##*/}"
fi
