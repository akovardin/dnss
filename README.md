# dnss

Минимальный DNS-клиент на Zig. Отправляет A-запрос к `8.8.8.8` и выводит IP-адреса с TTL.

## Сборка

```
zig build
```

## Использование

```
./zig-out/bin/dnss [домен]
```

Если домен не указан, по умолчанию запрашивается `google.com`.

### Пример

```
$ ./zig-out/bin/dnss github.com

DNS query (28 bytes):
  AA AA 01 00 00 01 00 00 00 00 00 00 06 67 69 74
  68 75 62 03 63 6F 6D 00 00 01 00 01
Query: github.com (28 bytes) -> 8.8.8.8:53

Received 44 bytes

Resolved IP: 20.26.156.215
TTL        : 60 seconds
```
