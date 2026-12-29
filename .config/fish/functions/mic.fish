function mic --description "Use Android phone as microphone: mic (cable) or mic wifi"
    # unprocessed: the phone's own processing buries the voice in rasp while the laptop charges
    # sink "phone" and source "phone_mic": ~/.config/pipewire/filter-chain.conf.d/phone-mic.conf
    systemctl --user start filter-chain.service
    or return
    # a leftover Wi-Fi connection next to the cable makes scrcpy refuse to choose
    adb disconnect >/dev/null 2>&1
    set -l link --select-usb --audio-buffer=30
    if test "$argv[1]" = wifi
        set link --tcpip --audio-buffer=200
        set -e argv[1]
    end
    # raw: flac waits to fill a block before sending, which adds delay
    SDL_AUDIODRIVER=pipewire PIPEWIRE_NODE=phone scrcpy $link --no-video --no-window --audio-source=mic-unprocessed --audio-codec=raw $argv
end
