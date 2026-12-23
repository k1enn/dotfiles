# DPI bypass (thay greentunnel)

greentunnel cũ là spoofdpi, chỉ là proxy 127.0.0.1:8080. Nó chỉ chạy trên GNOME vì browser đọc proxy từ gsettings. Bản mới chạy cho toàn hệ thống, dùng được với mọi DE và mọi app.

* DNS mã hoá: systemd-resolved dùng DNS over TLS tới 1.1.1.1
* Bypass SNI: zapret2 (nfqueue, không cần proxy)

## 1. Xoá greentunnel cũ

```
sudo rm /usr/local/bin/spoofdpi
rm -rf ~/.config/spoofdpi
gsettings set org.gnome.system.proxy mode 'none'
```

Function fish `greentunnel` đã được xoá khỏi repo. Mở shell mới để nó biến mất.

## 2. DNS mã hoá

```
sudo mkdir -p /etc/systemd/resolved.conf.d
sudo cp ~/.dotfiles/etc/systemd/resolved.conf.d/dns-over-tls.conf /etc/systemd/resolved.conf.d/
sudo systemctl restart systemd-resolved
resolvectl status | head -5
```

Dòng đầu phải có `+DNSOverTLS`. Thử vào web bị chặn. Nếu đã vào được thì dừng ở đây.

Nếu Tailscale MagicDNS hoặc DNS mạng nội bộ không chạy nữa, xoá dòng `Domains=~.` trong file config rồi restart lại.

## 3. zapret2 (chỉ khi vẫn bị chặn)

```
yay -S zapret2
sudo /opt/zapret2/blockcheck2.sh
```

Khi script hỏi domain thì nhập web bị chặn. Script sẽ in ra strategy chạy được. Dán strategy đó vào dòng `NFQWS2_OPT`:

```
sudo nano /opt/zapret2/config
sudo systemctl enable --now zapret2
```

Tắt tạm: `sudo systemctl stop zapret2`
