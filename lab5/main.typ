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
На хосте уже был адаптер `vboxnet0`. Ему назначен адрес `10.10.10.254/24`, маска `255.255.255.0`. Сервер DHCP выключен: адреса гостей задаются вручную (@fig-hostonly). Маршрут по умолчанию остался через Wi-Fi, `192.168.0.1`. Отдельного шлюза на `vboxnet0` нет (@fig-host-route).

#figure(
  image("images/1_hostonly.png", width: 88%),
  caption: [Host-only адаптер vboxnet0: 10.10.10.254/24, DHCP выключен],
) <fig-hostonly>

#figure(
  image("images/2_host_route.png", width: 100%),
  caption: [Адрес vboxnet0 и маршрут по умолчанию на Fedora],
) <fig-host-route>

Виртуальная машина `PVE` создана в VirtualBox из образа `proxmox-ve_9.3-1.iso`. Тип — Linux, Debian (64-bit). Автоматическая установка VirtualBox отключена (@fig-pve-create). Параметры машины (@fig-pve-summary):

- оперативная память — 6144 МБ, процессоры — 4;
- вложенная виртуализация Nested VT-x/AMD-V включена;
- диск — динамический VDI `PVE.vdi`, 64 ГБ;
- оптический привод — ISO Proxmox VE;
- адаптер 1 — Intel PRO/1000 MT Desktop, режим NAT;
- адаптер 2 — тот же тип, виртуальный адаптер хоста `vboxnet0`.

#figure(
  image("images/3_pve_create.png", width: 78%),
  caption: [Создание виртуальной машины PVE],
) <fig-pve-create>

#figure(
  image("images/4_pve_summary.png", width: 72%),
  caption: [Параметры PVE: память, процессоры, вложенная виртуализация, диск и оба адаптера],
) <fig-pve-summary>

У адаптера 2 включён неразборчивый режим «Разрешить всё», кабель подключён (@fig-adapter2). Так хост видит не только Proxmox, но и машины за его мостом.

#figure(
  image("images/5_adapter2.png", width: 82%),
  caption: [Адаптер 2: vboxnet0, неразборчивый режим «Разрешить всё»],
) <fig-adapter2>

Proxmox VE установлен графическим установщиком на единственный диск 64 ГБ (@fig-install-disk). В качестве управляющего выбран первый интерфейс `nic0` с MAC `08:00:27:01:f0:a6`. Имя узла — `pve.lab`, адрес `10.0.2.15/24`, шлюз `10.0.2.2`, DNS `10.0.2.3` (@fig-install-net). Это сеть NAT VirtualBox, она становится мостом `vmbr0`.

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

```
auto nic1
iface nic1 inet manual

auto vmbr1
iface vmbr1 inet static
        address 10.10.10.1/24
        bridge-ports nic1
        bridge-stp off
        bridge-fd 0
        post-up iptables -t nat -A POSTROUTING -s '10.10.10.0/24' -o vmbr0 -j MASQUERADE
        post-down iptables -t nat -D POSTROUTING -s '10.10.10.0/24' -o vmbr0 -j MASQUERADE
```

`post-up` включает NAT для подсети гостей, `post-down` снимает правило при остановке моста.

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

- `vmbr0` — `10.0.2.15/24`, `vmbr1` — `10.10.10.1/24`;
- маршрут по умолчанию — `10.0.2.2` через `vmbr0`, сеть `10.10.10.0/24` — через `vmbr1`;
- `net.ipv4.ip_forward = 1`;
- в `POSTROUTING` есть `MASQUERADE` для источника `10.10.10.0/24` и исходящего интерфейса `vmbr0`.

#figure(
  image("images/11_net_check.png", width: 100%),
  caption: [Адреса мостов, маршрут, ip_forward и правило MASQUERADE],
) <fig-net-check>

С Fedora открыт `https://10.10.10.1:8006`. Вход выполнен как `root`, realm Linux PAM. В веб-интерфейсе виден узел `pve`, версия Proxmox VE 9.3.1 (@fig-web).

#figure(
  image("images/12_web.png", width: 100%),
  caption: [Веб-интерфейс Proxmox VE по адресу 10.10.10.1:8006],
) <fig-web>

// Дальше по заданию, тем же уровнем заголовков:
// == Часть 2. Создание виртуальной машины
// === 2.1. Загрузка ISO-образа
// === 2.2. Создание виртуальной машины
// === 2.3. Установка Debian и настройка статического адреса
// == Часть 3. Создание LXC-контейнера
// === 3.1. Загрузка шаблона
// === 3.2. Создание контейнера
// === 3.3. Запуск и проверка контейнера
// == Часть 4. Проверка связи между LXC-контейнером и виртуальной машиной
// == Часть 5. Подключение к виртуальной машине по SSH

= Заключение
- Proxmox VE 9.3.1 установлен в виртуальной машине `PVE`: 4 процессора, 6144 МБ памяти, диск 64 ГБ. Вложенная виртуализация включена.
- Адаптер 1 работает в режиме NAT и входит в `vmbr0` (`10.0.2.15/24`). Адаптер 2 подключён к `vboxnet0` с неразборчивым режимом «Разрешить всё» и входит в `vmbr1` (`10.10.10.1/24`).
- На Fedora у `vboxnet0` адрес `10.10.10.254/24`, шлюза на этом интерфейсе нет.
- Включена пересылка IPv4. Для подсети `10.10.10.0/24` настроено правило MASQUERADE через `vmbr0`.
- Веб-интерфейс открывается с хоста по адресу `https://10.10.10.1:8006`.
