rofi_theme="${XDG_CONFIG_HOME:-$HOME/.config}/rofi/themes/glass.rasi"

volume_status() {
  local target="$1"
  local line percent

  line="$(wpctl get-volume "$target" 2>/dev/null || printf 'Volume: 0.00')"
  percent="$(awk '{ printf "%.0f", $2 * 100 }' <<< "$line")"

  if grep -q '\[MUTED\]' <<< "$line"; then
    printf 'muted (%s%%)' "$percent"
  else
    printf '%s%%' "$percent"
  fi
}

select_device() {
  local device_type="$1"
  local title="$2"
  local jq_filter selection_index row
  local -a rows names descriptions

  if [[ "$device_type" == "sinks" ]]; then
    jq_filter='.[] | [.name, (.description // .properties["device.description"] // .name)] | @tsv'
  else
    jq_filter='.[] | select((.monitor_source // "") == "") | [.name, (.description // .properties["device.description"] // .name)] | @tsv'
  fi

  mapfile -t rows < <(pactl -f json list "$device_type" | jq -r "$jq_filter")
  if (( ${#rows[@]} == 0 )); then
    notify-send "Audio Mixer" "No audio devices found"
    return
  fi

  names=()
  descriptions=()
  for row in "${rows[@]}"; do
    names+=("${row%%$'\t'*}")
    descriptions+=("${row#*$'\t'}")
  done

  selection_index="$(printf '%s\n' "${descriptions[@]}" | rofi -dmenu -i -format i \
    -p "$title" -theme "$rofi_theme")" || return
  [[ "$selection_index" =~ ^[0-9]+$ ]] || return
  (( selection_index < ${#names[@]} )) || return

  if [[ "$device_type" == "sinks" ]]; then
    pactl set-default-sink "${names[$selection_index]}"
    while IFS= read -r stream_id; do
      [[ -n "$stream_id" ]] && pactl move-sink-input "$stream_id" "${names[$selection_index]}" || true
    done < <(pactl list short sink-inputs | awk '{ print $1 }')
  else
    pactl set-default-source "${names[$selection_index]}"
    while IFS= read -r stream_id; do
      [[ -n "$stream_id" ]] && pactl move-source-output "$stream_id" "${names[$selection_index]}" || true
    done < <(pactl list short source-outputs | awk '{ print $1 }')
  fi
}

while true; do
  sink_status="$(volume_status @DEFAULT_AUDIO_SINK@)"
  source_status="$(volume_status @DEFAULT_AUDIO_SOURCE@)"

  options=(
    "  Output: $sink_status"
    "󰝝  Output +5%"
    "󰝞  Output -5%"
    "󰓃  Select output device"
    "  Microphone: $source_status"
    "󰍬  Microphone +5%"
    "󰍭  Microphone -5%"
    "󰋎  Select input device"
    "󰅖  Close"
  )

  choice="$(printf '%s\n' "${options[@]}" | rofi -dmenu -i \
    -p "Audio" -theme "$rofi_theme" \
    -theme-str 'window { width: 24%; } listview { lines: 9; }')" || exit 0

  case "$choice" in
    "  Output:"*)
      wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle
      ;;
    "󰝝  Output +5%")
      wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+
      ;;
    "󰝞  Output -5%")
      wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-
      ;;
    "󰓃  Select output device")
      select_device sinks "Output device"
      ;;
    "  Microphone:"*)
      wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle
      ;;
    "󰍬  Microphone +5%")
      wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SOURCE@ 5%+
      ;;
    "󰍭  Microphone -5%")
      wpctl set-volume @DEFAULT_AUDIO_SOURCE@ 5%-
      ;;
    "󰋎  Select input device")
      select_device sources "Input device"
      ;;
    "󰅖  Close" | "")
      exit 0
      ;;
  esac
done
