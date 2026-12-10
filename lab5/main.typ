// ---------------------------------------------------------------------------
// Данные отчёта
// ---------------------------------------------------------------------------
#let lab-number = 5
#let lab-title = [Знакомство с Proxmox VE. Управление виртуальными машинами и LXC-контейнерами]
#let variant = none
#let group = [P3418]
#let student = [Анкудинов К. К.]
#let teacher-degree = [к.т.н.]
#let teacher-position = [доцент]
#let teacher = [Белозубов А. В.]
#let city = [Санкт-Петербург]
#let year = datetime.today().year()
#let text-font = ("Times New Roman", "PT Serif")
#let mono-font = ("Courier New", "Menlo")
#let indent = 1.25cm
#let line-gap = 0.5em

// ---------------------------------------------------------------------------
// Оформление
// ---------------------------------------------------------------------------
#set text(
  font: text-font,
  size: 14pt,
  fill: black,
  lang: "ru",
  region: "RU",
  hyphenate: true,
)

#set par(
  justify: true,
  leading: line-gap,
  spacing: line-gap,
  first-line-indent: (amount: indent, all: true),
  linebreaks: "optimized",
)

#set list(indent: indent, marker: [•])
#set enum(indent: indent, numbering: "1.")
#set terms(separator: [ — ], hanging-indent: indent)
#set heading(numbering: none)

#show heading: it => {
  let size = if it.level == 1 { 16pt } else if it.level == 2 { 15pt } else { 14pt }
  set align(center)
  set text(font: text-font, size: size, weight: "bold", hyphenate: false)
  set par(first-line-indent: 0pt, justify: false, leading: line-gap)
  if it.level == 1 { pagebreak(weak: true) }
  block(width: 100%, above: 1.6em, below: 1.2em, sticky: true, upper(it.body))
}

#set figure(supplement: [Рисунок], numbering: "1")
#set figure.caption(separator: [ — ])
#show figure.where(kind: table): set figure(supplement: [Таблица])
#show figure.where(kind: table): set figure.caption(position: top)
#show figure: set par(first-line-indent: 0pt, justify: false)
#show figure: set align(center)
#show figure: set block(above: 1em, below: 1.2em)
#show figure.caption: it => {
  set text(size: 14pt, weight: "regular")
  set par(first-line-indent: 0pt, justify: false)
  it
}

#show table: set par(first-line-indent: 0pt, justify: false)
#set table(inset: 6pt, stroke: 0.5pt + black, align: left)

#show raw.where(block: false): set text(font: mono-font, size: 12pt)
#show raw.where(block: true): it => {
  set text(font: mono-font, size: 12pt)
  set par(first-line-indent: 0pt, justify: false, leading: 0.55em)
  block(width: 100%, inset: (left: indent, y: 0.35em), it)
}

#show link: set text(fill: black)

// ---------------------------------------------------------------------------
// Титульный лист
// ---------------------------------------------------------------------------
#set page(
  paper: "a4",
  margin: (left: 30mm, right: 20mm, top: 10mm, bottom: 10mm),
  numbering: none,
  header: none,
  footer: none,
)

#set align(center)
#set par(justify: false, first-line-indent: 0pt)
#set text(hyphenate: false)

Министерство науки и высшего образования Российской Федерации \
федеральное государственное автономное образовательное учреждение высшего образования \
«Национальный исследовательский университет ИТМО»

#v(1.5em)
Факультет программной инженерии и компьютерной техники \

#v(1fr)
Дисциплина «Технологии виртуализации» \

#v(1em)
*Отчёт по лабораторной работе № #lab-number* \
#lab-title

#v(1fr)

#align(right)[
  #box[
    #set align(left)
    #underline[Группа:  #group]
    #v(1em)
    #underline[Выполнил]: #student
    #v(1em)
    #underline[Проверил]: \
    #teacher-degree #teacher-position \
    #teacher
  ]
]

#v(1fr)

#city
#linebreak()
#year

// ---------------------------------------------------------------------------
// Основной текст
// ---------------------------------------------------------------------------
#set page(
  paper: "a4",
  margin: (left: 30mm, right: 10mm, top: 20mm, bottom: 20mm),
  header: none,
  footer: context {
    set text(font: text-font, size: 11pt, weight: "regular")
    align(center, counter(page).display("1"))
  },
)
#set align(left)
#set par(justify: true, first-line-indent: (amount: indent, all: true))
#set text(hyphenate: true)
#counter(page).update(2)

#heading(outlined: false)[Оглавление]
#{
  set par(first-line-indent: 0pt, justify: false)
  outline(title: none, indent: 1.2em, depth: 3)
}

= Введение
Лабораторная работа выполняется на Fedora. Гипервизор — Oracle VirtualBox. Proxmox VE установлен отдельной виртуальной машиной. Подсеть гостей — `10.10.10.0/24`: на Wi-Fi занята только `192.168.0.0/24`, пересечения нет.

== Цель работы
Освоить базовую установку и настройку Proxmox VE, создать виртуальную машину и системный LXC-контейнер, настроить сетевое взаимодействие между ними и проверить доступ к внешней сети.

== Задачи работы
+ Установить Proxmox VE в виртуальной машине и получить доступ к веб-интерфейсу.
+ Создать Linux bridge и настроить маршрутизацию с трансляцией сетевых адресов (NAT).
+ Создать виртуальную машину с Debian и LXC-контейнер с Alpine Linux.
+ Назначить статические IP-адреса, проверить доступ в интернет и связь между гостевыми системами.
+ Настроить SSH-доступ к виртуальной машине.

= Выполнение

== Часть 1. Установка Proxmox VE и настройка сети

=== 1.1. Подготовка и установка
На хосте настроен адаптер `vboxnet0`. Ему назначен адрес `10.10.10.254/24`, маска `255.255.255.0`. Сервер DHCP выключен: адреса гостей задаются вручную (@fig-hostonly, @fig-host-route).

#figure(
  image("images/1_hostonly.png", width: 88%),
  caption: [Host-only адаптер vboxnet0: 10.10.10.254/24, DHCP выключен],
) <fig-hostonly>

#figure(
  image("images/2_host_route.png", width: 100%),
  caption: [Адрес vboxnet0 и маршрут по умолчанию на Fedora],
) <fig-host-route>

Виртуальная машина `PVE` создана в VirtualBox из образа `proxmox-ve_9.3-1.iso` (@fig-pve-create). 

Параметры машины (@fig-pve-summary):
- оперативная память — 6144 МБ
- процессоры — 4;
- вложенная виртуализация Nested VT-x/AMD-V включена;
- диск — 64 ГБ;
- адаптер 1 — NAT;
- адаптер 2 — `vboxnet0`.

#figure(
  image("images/3_pve_create.png", width: 78%),
  caption: [Создание виртуальной машины PVE],
) <fig-pve-create>

#figure(
  image("images/4_pve_summary.png", width: 72%),
  caption: [Параметры PVE: память, процессоры, вложенная виртуализация, диск и оба адаптера],
) <fig-pve-summary>

#figure(
  image("images/5_adapter2.png", width: 82%),
  caption: [Адаптер 2: vboxnet0],
) <fig-adapter2>

Proxmox VE установлен графическим установщиком на единственный диск 64 ГБ (@fig-install-disk). 

Имя узла — `pve.lab`, адрес `10.0.2.15/24`, шлюз `10.0.2.2`, DNS `10.0.2.3` (@fig-install-net). Это сеть NAT VirtualBox, она становится мостом `vmbr0`.

#figure(
  image("images/6_install_disk.png", width: 92%),
  caption: [Выбор диска установщика Proxmox VE],
) <fig-install-disk>

#figure(
  image("images/7_install_net.png", width: 78%),
  caption: [Сеть установщика: nic0, pve.lab, 10.0.2.15/24],
) <fig-install-net>

После установки ISO отсоединён, загрузка идёт с жёсткого диска. В консоли `root` маршрут к `77.88.8.8` уходит через `vmbr0`, адрес источника `10.0.2.15`, шлюз `10.0.2.2`. `ping` получил 4 ответа из 4 (@fig-pve-ping). Второй адаптер — `nic1`.

#figure(
  image("images/8_pve_ping.png", width: 100%),
  caption: [Интерфейсы Proxmox, маршрут в интернет и ping 77.88.8.8],
) <fig-pve-ping>

=== 1.2. Создание внутреннего моста vmbr1
Перед правкой сохранена копия `/etc/network/interfaces`. Блок `vmbr0`, созданный установщиком, не менялся: адрес `10.0.2.15/24`, шлюз `10.0.2.2`, порт `nic0`. Для уже существующего `nic1` добавлен `auto nic1`. В конец файла, до строки `source`, добавлен мост `vmbr1` (@fig-interfaces):

#figure(
  image("images/9_interfaces.png", width: 100%),
  caption: [/etc/network/interfaces: vmbr0 и добавленный vmbr1],
) <fig-interfaces>

=== 1.3. Включение маршрутизации и применение настроек
Пересылка IPv4 включена постоянно:

```bash
printf 'net.ipv4.ip_forward=1\n' > /etc/sysctl.d/99-pve-lab.conf
sysctl --system
ifreload -a
```

После применения (@fig-net-check):

- `vmbr0` — `10.0.2.15/24`
- `vmbr1` — `10.10.10.1/24`;
- маршрут по умолчанию — `10.0.2.2` через `vmbr0`
- сеть `10.10.10.0/24` — через `vmbr1`;
- `net.ipv4.ip_forward = 1`;
- в `POSTROUTING` есть `MASQUERADE` для источника `10.10.10.0/24` и исходящего интерфейса `vmbr0`.

#figure(
  image("images/11_net_check.png", width: 100%),
  caption: [Адреса мостов, маршрут, ip_forward и правило MASQUERADE],
) <fig-net-check>

С Fedora открыт `https://10.10.10.1:8006`. Вход выполнен как `root`. В веб-интерфейсе виден узел `pve`, версия Proxmox VE 9.3.1 (@fig-web).

#figure(
  image("images/12_web.png", width: 100%),
  caption: [Веб-интерфейс Proxmox VE по адресу 10.10.10.1:8006],
) <fig-web>

// Дальше по заданию, тем же уровнем заголовков:

== Часть 2. Создание виртуальной машины

=== 2.1. Загрузка ISO-образа
Образ `debian-13.8.0-amd64-netinst.iso` скопирован с хоста командой `scp` в хранилище `local` и виден в разделе ISO Images веб-интерфейса (@fig-iso).

#figure(
  image("images/13_iso_web.png", width: 100%),
  caption: [Образ Debian 13 в хранилище local],
) <fig-iso>

=== 2.2. Создание виртуальной машины
Мастером Create VM создана виртуальная машина с параметрами из задания (@fig-vm-confirm):

- VM ID `100`, имя `AnkudinovKirill`;
- диск 32 ГиБ;
- 1 сокет, 1 ядро, память 2048 МиБ;
- сеть — `vmbr1`.

#figure(
  image("images/14_vm_confirm.png", width: 100%),
  caption: [Окно Create Virtual Machine перед подтверждением создания],
) <fig-vm-confirm>

=== 2.3. Установка Debian и настройка статического адреса
Имя машины — `ankudinov`.

В установщике Debian сеть настроена вручную:
- адрес `10.10.10.10`
- маска `255.255.255.0`
- шлюз `10.10.10.1`
- DNS `1.1.1.1`.

#linebreak()

После установки выполнены проверки (@fig-vm-ip, @fig-vm-ping, @fig-vm-trace):

- адрес `10.10.10.10/24`, шлюз `10.10.10.1`;
- `ping 10.10.10.1`, `ping 77.88.8.8` и `ping ya.ru` — по 4 ответа без потерь;
- трасса до `77.88.8.8` начинается с `10.10.10.1`; отдельные узлы отвечают `*`, что ошибкой не считается.

#figure(
  image("images/15_vm_ip.png", width: 100%),
  caption: [Адрес и маршрут установленной Debian],
) <fig-vm-ip>

#figure(
  image("images/16_vm_ping.png", width: 100%),
  caption: [Ping шлюза, внешнего адреса и ya.ru из Debian],
) <fig-vm-ping>

#figure(
  image("images/17_vm_traceroute.png", width: 100%),
  caption: [Traceroute 77.88.8.8 из Debian],
) <fig-vm-trace>

== Часть 3. Создание LXC-контейнера

=== 3.1. Загрузка шаблона
Из каталога CT Templates загружен шаблон `alpine-3.24-default_20261105_amd64.tar.xz` (@fig-ct-template).

#figure(
  image("images/18_ct_template.png", width: 100%),
  caption: [Шаблон alpine-3.24 в хранилище local],
) <fig-ct-template>

=== 3.2. Создание контейнера
Мастером Create CT создан контейнер со следующими параметрами (@fig-ct-confirm):

- CT ID `200`, имя `ct-test`, непривилегированный;
- шаблон Alpine, диск 2 ГиБ, 1 ядро, память 256 МиБ;
- сеть — мост `vmbr1`, адрес `10.10.10.20/24`, шлюз `10.10.10.1`;
- DNS `1.1.1.1`.

#figure(
  image("images/19_ct_confirm.png", width: 100%),
  caption: [Окно Create LXC Container перед подтверждением создания],
) <fig-ct-confirm>

=== 3.3. Запуск и проверка контейнера

- адрес `10.10.10.20/24`, шлюз `10.10.10.1` (@fig-ct-ip):
- `ping 10.10.10.1`, `ping 77.88.8.8` и `ping ya.ru` — без потерь (@fig-ct-ping);
- после `apk add traceroute` трасса до `77.88.8.8` начинается с `10.10.10.1` (@fig-ct-trace).

#figure(
  image("images/20_ct_ip.png", width: 100%),
  caption: [Адрес и маршрут внутри контейнера],
) <fig-ct-ip>

#figure(
  image("images/21_ct_ping.png", width: 100%),
  caption: [Ping шлюза, внешнего адреса и ya.ru из контейнера],
) <fig-ct-ping>

#figure(
  image("images/22_ct_traceroute.png", width: 100%),
  caption: [Traceroute 77.88.8.8 из контейнера],
) <fig-ct-trace>

== Часть 4. Проверка связи между LXC-контейнером и виртуальной машиной
Обе гостевые системы работают на мосту `vmbr1` в подсети `10.10.10.0/24`.

- Из Debian контейнер отвечает на `ping 10.10.10.20` без потерь (@fig-ping-from-vm).
- Из контейнера Debian отвечает на `ping 10.10.10.10` (@fig-ping-from-ct).

#figure(
  image("images/23_ping_from_vm.png", width: 100%),
  caption: [Ping 10.10.10.20 из Debian],
) <fig-ping-from-vm>

#figure(
  image("images/24_ping_from_ct.png", width: 100%),
  caption: [Ping 10.10.10.10 из контейнера],
) <fig-ping-from-ct>

== Часть 5. Подключение к виртуальной машине по SSH
В Debian служба SSH установлена и включена: ```bash
apt install openssh-server`, `systemctl enable --now ssh
```

Состояние — `active (running)` (@fig-ssh-server).

#figure(
  image("images/25_ssh_server.png", width: 100%),
  caption: [Включение SSH-сервера в Debian],
) <fig-ssh-server>

В контейнер установлен SSH-клиент `openssh-client` (@fig-ssh-client). С контейнера выполнено подключение к виртуальной машине по адресу `10.10.10.10` (@fig-ssh-login).

#figure(
  image("images/26_ssh_client.png", width: 100%),
  caption: [Установка openssh-client в контейнере],
) <fig-ssh-client>

#figure(
  image("images/27_ssh_login.png", width: 100%),
  caption: [SSH-подключение из контейнера к Debian],
) <fig-ssh-login>

== Дополнительное задание
*Вариант 95*: 
доступ к nginx в контейнере по имени `ct.local` с виртуальной машины.

Подготовка контейнера:
- В контейнер установлен nginx (@fig-nginx-install). 
- Сайт обслуживает простая конфигурация на порту 80 (@fig-nginx-config). 
- Служба запущена; страница доступна внутри контейнера (@fig-nginx-check).

#figure(
  image("images/28_nginx_install.png", width: 100%),
  caption: [Установка nginx в контейнер],
) <fig-nginx-install>

#figure(
  image("images/29_nginx_config.png", width: 100%),
  caption: [Конфигурация nginx на порту 80],
) <fig-nginx-config>

#figure(
  image("images/30_nginx_check.png", width: 100%),
  caption: [Запуск службы и проверка страницы внутри контейнера],
) <fig-nginx-check>

- На виртуальной машине в `/etc/hosts` добавлена запись `10.10.10.20 ct.local` (@fig-hosts-setup). 
- Команда `curl http://ct.local` вернула страницу nginx из контейнера (@fig-curl-check).

#figure(
  image("images/31_hosts_setup.png", width: 100%),
  caption: [Запись 10.10.10.20 ct.local в /etc/hosts виртуальной машины],
) <fig-hosts-setup>

#figure(
  image("images/32_curl_check.png", width: 100%),
  caption: [curl http://ct.local со страницы nginx из контейнера],
) <fig-curl-check>

= Заключение
- Proxmox VE 9.3.1 установлен в виртуальной машине `PVE`: 4 процессора, 6144 МБ памяти, диск 64 ГБ. Вложенная виртуализация включена.
- Адаптер 1 работает в режиме NAT и входит в `vmbr0` (`10.0.2.15/24`). Адаптер 2 подключён к `vboxnet0` с неразборчивым режимом «Разрешить всё» и входит в `vmbr1` (`10.10.10.1/24`).
- На Fedora у `vboxnet0` адрес `10.10.10.254/24`, шлюза на этом интерфейсе нет.
- Включена пересылка IPv4. Для подсети `10.10.10.0/24` настроено правило MASQUERADE через `vmbr0`.
- Веб-интерфейс открывается с хоста по адресу `https://10.10.10.1:8006`.
- Создана виртуальная машина `AnkudinovKirill` (VM ID 100) с Debian 13: адрес `10.10.10.10/24`, шлюз и DNS работают, доступ в интернет через NAT есть.
- Создан LXC-контейнер `ct-test` (CT ID 200) на шаблоне Alpine: адрес `10.10.10.20/24`, шлюз и DNS работают.
- Debian и контейнер взаимодействуют напрямую через мост `vmbr1` в обе стороны.
- К Debian выполнено SSH-подключение из LXC-контейнера.
- В контейнере установлен nginx, виртуальная машина обращается к нему по имени `ct.local` через запись в `/etc/hosts`.

