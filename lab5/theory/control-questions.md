# Контрольные вопросы по лабораторной работе №5

Короткие ответы по методичке «Знакомство с Proxmox VE». Схема работы: узел Proxmox во внешней виртуальной машине, мост `vmbr0` на NAT, мост `vmbr1` с адресом `10.10.10.1/24`, Debian `10.10.10.10`, Alpine `10.10.10.20`.

## 1. Назначение и состав Proxmox VE

**Proxmox VE** — дистрибутив на базе Debian, на котором с одного узла запускают виртуальные машины и системные контейнеры. Управление одно: веб-интерфейс, REST API и набор команд на узле. В работе узел ставится гостем VirtualBox, а уже внутри него живут ВМ Debian и LXC-контейнер Alpine.

Состав, который имеет смысл называть:

- **хост** — Debian и ядро Proxmox. На нём работают KVM и LXC;
- **KVM и QEMU** — аппаратная виртуализация. Виртуальная машина получает своё ядро. Команды этой части — `qm`;
- **LXC** — системные контейнеры на общем ядре узла. Команды — `pct`;
- **веб-интерфейс и API** — `pveproxy` слушает `https://узел:8006`, за ним `pvedaemon`. Тот же API вызывает графический интерфейс;
- **кластерная файловая система** `pmxcfs` смонтирована в `/etc/pve`. Конфигурации ВМ, контейнеров, хранилищ и пользователей лежат там и на одном узле тоже;
- **хранилища** (`pvesm`) — диски машин, корневые ФС контейнеров, ISO, шаблоны, резервные копии;
- **сеть** — мосты Linux (`vmbr`), конфиг в `/etc/network/interfaces`, применяет его ifupdown2;
- **резервное копирование** — `vzdump`, при желании отдельный Proxmox Backup Server;
- **пользователи** — `pveum`. Вход `root` в работе идёт через realm Linux PAM.

Рядом крутятся службы статистики `pvestatd` и, если узлов несколько, corosync. В этой лабораторной кластер из одного узла `pve`.

## 2. Виртуальная машина и системный контейнер

**Виртуальная машина** в Proxmox — процесс QEMU, которому KVM отдаёт виртуальный процессор, память и устройства. Внутри своё ядро и своя ОС. Debian в работе — такая машина: VMID `100`, 2048 МиБ, диск 32 ГиБ, сетевая карта VirtIO на мосте `vmbr1`. Запуск измеряется десятками секунд, гостю нужен полный установочный образ.

**Системный контейнер** — изолированная Linux-система на ядре узла. Свои процессы, сеть, файловая система и пользователи дают пространства имён, потолок по CPU и памяти — cgroups. Внутри есть init и службы, заходят как в обычную систему. Alpine в работе — контейнер `200`: шаблон, 256 МиБ, диск 2 ГиБ, тот же мост. Старт занимает секунды, отдельное ядро не грузится.

Своё ядро даёт машине чужую ОС, свой загрузочный цикл и более жёсткую границу: сбой гостя остаётся внутри QEMU. Контейнер легче по памяти и диску и плотнее садится на узел, при этом дыра в общем ядре касается узла и соседних контейнеров. Windows и другое ядро контейнером LXC не поставить. Вложенная аппаратная виртуализация нужна машине внутри Proxmox. Контейнеру она не нужна: гипервизор он не запускает.

**Непривилегированный контейнер** (галочка в мастере, в работе она включена) отображает UID: root внутри — обычный пользователь узла с большим номером, обычно с 100000. Привилегированный контейнер ближе к правам root узла, его без отдельной причины не включают.

## 3. Установка Proxmox VE и вложенная виртуализация

Узлу нужен 64-битный процессор с Intel VT-x или AMD-V, место под систему и диски гостей и память с запасом на сами гости. В работе внешней машине дают 4 ЦП, 8192 МБ и диск 64 ГБ: внутри ещё 2048 МБ у Debian и 256 МБ у Alpine. Установщик сам ставит Debian и пакеты Proxmox.

Порядок такой. ISO с сайта Proxmox, виртуальная машина с двумя адаптерами: первый NAT (интернет узла), второй Host-only (сеть `10.10.10.0/24` до основного компьютера, адрес там `10.10.10.254/24` без шлюза по умолчанию). На установке выбирают первый интерфейс: имя узла `pve.lab`, адрес, маска, шлюз и DNS этого адаптера становятся мостом `vmbr0`. Дальше страна, пояс, клавиатура, пароль root и почта. После перезагрузки ISO отсоединяют. Проверка: `ip -br link`, маршрут `ip route get 77.88.8.8`, веб-интерфейс `https://10.10.10.1:8006`.

**Вложенная аппаратная виртуализация** — гость сам получает флаги VT-x/AMD-V и может запускать KVM. Внешний гипервизор должен их отдать: во VirtualBox это «Включить Nested VT-x/AMD-V», из терминала `VBoxManage modifyvm PVE --nested-hw-virt on`. На узле Proxmox признак такой: `grep -E -c 'vmx|svm' /proc/cpuinfo` больше нуля. Ноль значит, что KVM гостей Proxmox не запустит. Контейнер LXC при этом стартует: ему нужно ядро узла, а не виртуальный VT-x.

## 4. Linux bridge, vmbr0 и vmbr1

**Linux bridge** — коммутатор в ядре. Интерфейсы из `bridge-ports` становятся его портами, кадры расходятся по MAC-адресам. У моста может быть свой IP-адрес: тогда узел сам находится в этой сети. Виртуальная машина подключается портом `tap`, контейнер — парой `veth`. Для гостя это обычная сетевая карта.

**`vmbr0`** собирает установщик. Порт — первый адаптер (NAT VirtualBox), адрес в работе `10.0.2.15/24`, шлюз `10.0.2.2`. Через этот мост узел выходит в интернет. Веб-интерфейс слушает порт 8006 на узле; с основного компьютера к нему идут по адресу второго моста, потому что сеть NAT снаружи не видна.

**`vmbr1`** добавляют вручную. Второй адаптер (Host-only) остаётся без своего адреса (`inet manual`) и входит в `bridge-ports`. Адрес `10.10.10.1/24` стоит на мосте. К нему подключены Debian и Alpine, поэтому они в одной сети второго уровня и пингуют друг друга напрямую. Тот же адрес — шлюз гостей. `bridge-stp off` и `bridge-fd 0` выключают spanning tree и нулевую задержку: порт сразу пересылает кадры, ждать на одном гипервизоре нечего.

Неразборчивый режим второго адаптера VirtualBox («Разрешить все») нужен, чтобы основной компьютер видел не только `10.10.10.1`, но и MAC-адреса гостей за мостом. Иначе открывается веб-интерфейс и не открывается SSH на Debian.

## 5. NAT, masquerading, ip_forward и POSTROUTING

Гости имеют адреса `10.10.10.0/24`. Внешняя сеть про них не знает. **NAT** подменяет адрес в пакете, чтобы ответ нашёл дорогу обратно.

Пакет Debian к `77.88.8.8` уходит на шлюз `10.10.10.1`. Ядро узла должно передать его с `vmbr1` на `vmbr0`. Это разрешает **`net.ipv4.ip_forward=1`**. Пока пересылка выключена, узел принимает чужой пакет и никуда его не отправляет. В работе флаг пишут в `/etc/sysctl.d/99-pve-lab.conf` и применяют `sysctl --system`, чтобы он пережил перезагрузку.

**`MASQUERADE`** — правило в цепочке **POSTROUTING** таблицы nat. Цепочка срабатывает после выбора исходящего интерфейса. Источник `10.10.10.0/24`, выход `vmbr0`: адрес отправителя заменяется на текущий адрес этого интерфейса (`10.0.2.15`). Соединение запоминает conntrack, ответный пакет возвращается гостю. Так устроен выход и у машины, и у контейнера. Фиксированный SNAT с прописанным адресом здесь хуже подходит: адрес NAT-адаптера VirtualBox узлу заранее не гарантирован, MASQUERADE берёт его в момент отправки.

Правило вешают на подъём моста (`post-up`) и снимают на опускании (`post-down`). После перезагрузки оно появляется снова вместе с `vmbr1`, отдельный `iptables-save` не нужен. Проверка: `sysctl net.ipv4.ip_forward` и `iptables -t nat -S POSTROUTING`.

## 6. Файл /etc/network/interfaces

Это конфиг ifupdown2, которым Proxmox поднимает интерфейсы узла. Веб-интерфейс правит тот же файл. Здесь описаны физические адаптеры и мосты: метод (`manual`, `static`, `dhcp`), адрес, `bridge-ports`, опции моста и команды `post-up` / `post-down`.

Перед правкой копируют файл (`cp /etc/network/interfaces /etc/network/interfaces.bak`). Блок `vmbr0`, который создал установщик, оставляют. В конец добавляют второй адаптер и `vmbr1`. Повторный блок для того же адаптера не пишут.

Применить без перезагрузки узла: **`ifreload -a`**. Команда перечитывает файл и приводит интерфейсы к нему. Если мост в выводе `ip -br address` так и не появился, узел перезагружают: `post-up` тогда отработает на чистом подъёме. Проверка — адрес `10.10.10.1/24` на `vmbr1`, маршрут по умолчанию через `vmbr0`, флаг пересылки и строка MASQUERADE.

Конфиг сети узла лежит локально в этом файле. Описание конкретной ВМ и контейнера (какой мост, какой адрес) лежит отдельно, в `/etc/pve/qemu-server/100.conf` и `/etc/pve/lxc/200.conf`.

## 7. Хранилища и типы содержимого

Хранилище в Proxmox — именованный бэкенд плюс список того, что на него разрешено класть. Бэкенды: каталог (`dir`), LVM, LVM-thin, ZFS, Btrfs, NFS, CIFS, iSCSI, RBD и CephFS, а также Proxmox Backup Server для копий.

Тип содержимого говорит, для чего каталог или пул годится:

- **images** — диски виртуальных машин;
- **rootdir** — корневая файловая система контейнера;
- **iso** — установочные образы;
- **vztmpl** — шаблоны контейнеров;
- **backup** — архивы `vzdump`;
- **snippets** — фрагменты конфигурации, cloud-init;
- **import** — диски, которые импортируют в ВМ.

Сразу после установки обычно есть два хранилища. **`local`** — каталог `/var/lib/vz`: ISO, шаблоны, резервные копии. **`local-lvm`** — тонкий том LVM: диски машин и корневые ФС контейнеров, со снимками. ISO на `local-lvm` не положить: у этого пула нет содержимого `iso`. Поэтому образ Debian в работе загружают в `local` → ISO Images, шаблон Alpine — в `local` → CT Templates, а диск ВМ мастер по умолчанию создаёт на `local-lvm`.

Список и свободное место: `pvesm status`. Содержимое одного хранилища: `pvesm list local`.

## 8. Параметры виртуальной машины

Мастер Create VM задаёт то, из чего QEMU соберёт гостя. Идентификатор **VMID** уникален на всём кластере, в работе это `100`, и контейнер с таким номером уже не создать. Имя (`AnkudinovKirill`) — подпись, на адрес оно не влияет.

Дальше по экранам:

- **ОС** — ISO из хранилища и тип гостя (Linux, ядро 2.6/3.x/4.x/5.x/6.x). Тип подсказывает выбор устройств;
- **система** — BIOS (SeaBIOS или UEFI/OVMF), машина, контроллер дисков. В работе VirtIO SCSI;
- **диск** — хранилище, шина, размер (32 ГиБ), кэш, discard. Шина VirtIO/SCSI требует драйвер в госте, у современного Debian он есть;
- **процессор** — сокеты и ядра (1 и 1), тип CPU. Тип `host` отдаёт флаги физического процессора, `x86-64-v2-AES` и похожие — переносимый набор;
- **память** — 2048 МиБ. Balloon умеет отдавать узлу простаивающую память, если в госте стоит агент;
- **сеть** — мост `vmbr1`, модель VirtIO, VLAN и файрвол при необходимости. Файрвол в работе снимают. VirtIO — паравиртуальная карта: меньше накладных расходов, чем у эмуляции e1000;
- **порядок загрузки** — сначала CD, после установки диск `scsi0`, привод отключают, иначе снова откроется меню ISO.

Те же поля потом меняет `qm set`. Конфиг пишется в `/etc/pve/qemu-server/100.conf`. Запуск, ACPI-выключение и снятие питания — `qm start`, `qm shutdown`, `qm stop`. Консоли внутри гостя у QEMU нет в виде `pct enter`: экран открывают noVNC в веб-интерфейсе или ставят в госте SSH.

## 9. Адрес, маска, шлюз, DNS и traceroute

**Адрес** назначает интерфейсу место в сети. **Маска** (или префикс `/24`) говорит, какая часть адреса — сеть, а какая — хост. `10.10.10.10/24` и `10.10.10.20/24` попадают в одну сеть `10.10.10.0/24`, поэтому ядро шлёт кадр соседу напрямую, без шлюза. Чужой адрес, например `77.88.8.8`, в эту сеть не входит: пакет уходит на **шлюз** `10.10.10.1`, и уже тот маршрутизирует дальше.

**DNS** переводит имя в адрес. На ping до `77.88.8.8` он не нужен. На `ping ya.ru` система спрашивает сервер `1.1.1.1`. Шлюз при этом доставляет сам DNS-запрос: сервер `1.1.1.1` тоже вне `10.10.10.0/24`. Пустой маршрут по умолчанию или выключенный `ip_forward` на узле ломает и внешний IP, и имена. Ошибка разрешения имени при живом `ping` до IP — уже про DNS, а не про мост.

**traceroute** рисует путь, поднимая TTL. Первый пакет с TTL 1 умирает на шлюзе, шлюз отвечает ICMP Time Exceeded, и в первой строке оказывается `10.10.10.1`. Дальше TTL растёт, отвечают следующие маршрутизаторы. **`*`** значит, что на этот зонд ответа не пришло: узел фильтрует ICMP, потерял пакет или не успел. Сам по себе `*` не доказывает, что сети нет. Смотрят конец: дошёл ли ping до адреса и открывается ли имя.

## 10. SSH: сервер, клиент, пароль и ключ

**SSH** даёт удалённую оболочку и копирование файлов поверх шифрованного канала. В работе сервер ставят на Debian, а клиент запускают на основном компьютере: `ssh пользователь@10.10.10.10`. Проброс порта VirtualBox не нужен, оба адреса уже в `10.10.10.0/24`.

**Сервер** — `sshd` из пакета `openssh-server`. Он слушает TCP 22. Включают и ставят в автозагрузку одной командой: `systemctl enable --now ssh`. Проверка: `systemctl status ssh` и `ss -tlnp | grep ':22'`. **Клиент** — команда `ssh` (пакет `openssh-client`). Он инициирует соединение, сверяет отпечаток ключа сервера при первом входе и передаёт учётные данные. Сервер без клиента только ждёт, клиент без сервера на `10.10.10.10` получает отказ в соединении.

**Парольная аутентификация**: клиент передаёт пароль, сервер сверяет его с хешем в системе. Так входили в работе, под обычным пользователем, заведённым в установщике. **Ключевая**: на клиенте есть пара ключей, на сервере в `~/.ssh/authorized_keys` лежит открытая половина. Клиент доказывает владение закрытым ключом, пароль по сети не ходит. Закрытый ключ с клиента не копируют. Пароль проще включить на один раз, ключ оставляют для постоянного входа и для входа без интерактивного вопроса.

`pct enter` к SSH не относится. Это вход с узла Proxmox в пространства имён уже запущенного контейнера, порт 22 там не нужен.

---

# Команды, которые могут спросить

Где выполнять: **Fedora** — основной компьютер и VirtualBox; **узел** — консоль Proxmox или Shell в веб-интерфейсе; **Debian** — Console ВМ `100`; **Alpine** — оболочка после `pct enter 200`.

Идентификаторы из работы: ВМ `100`, контейнер `200`, хранилище образов `local`, дисковый пул `local-lvm`, мосты `vmbr0` и `vmbr1`.

## Сеть и установка из работы

На Fedora, до запуска Proxmox:

```bash
ip -br addr
ip route
VBoxManage list hostonlyifs
VBoxManage hostonlyif create
VBoxManage hostonlyif ipconfig vboxnet0 --ip 10.10.10.254 --netmask 255.255.255.0
VBoxManage list dhcpservers
VBoxManage dhcpserver modify --interface=vboxnet0 --disable
VBoxManage modifyvm PVE --nested-hw-virt on --nicpromisc2 allow-all
sha256sum proxmox-ve_9.3-1.iso
```

На узле Proxmox:

```bash
grep -E -c 'vmx|svm' /proc/cpuinfo
ip -br link
ip route get 77.88.8.8
ping -c 4 77.88.8.8
cp /etc/network/interfaces /etc/network/interfaces.bak
nano /etc/network/interfaces
printf 'net.ipv4.ip_forward=1\n' > /etc/sysctl.d/99-pve-lab.conf
sysctl --system
ifreload -a
ip -br address
ip route
sysctl net.ipv4.ip_forward
iptables -t nat -S POSTROUTING
```

Фрагмент, который дописывают в `interfaces` (`<NIC2>` — второй адаптер, часто `enp0s8`):

```
auto <NIC2>
iface <NIC2> inet manual

auto vmbr1
iface vmbr1 inet static
        address 10.10.10.1/24
        bridge-ports <NIC2>
        bridge-stp off
        bridge-fd 0
        post-up iptables -t nat -A POSTROUTING -s '10.10.10.0/24' -o vmbr0 -j MASQUERADE
        post-down iptables -t nat -D POSTROUTING -s '10.10.10.0/24' -o vmbr0 -j MASQUERADE
```

Поднять один мост заново, если правили уже существующий: `ifdown vmbr1 && ifup vmbr1`. Смотреть таблицу MAC на мосте: `bridge link` и `bridge fdb show`.

## Шаблоны контейнеров: pveam

Каталог шаблонов обновляется с сайта Proxmox, файл кладётся в хранилище с содержимым `vztmpl`.

```bash
pveam update
pveam available
pveam available --section system
pveam download local alpine-3.22-default_20250101_amd64.tar.xz
pveam list local
pveam remove local alpine-3.22-default_20250101_amd64.tar.xz
```

Имя файла в `download` берут из вывода `available`. В веб-интерфейсе то же самое: `local` → CT Templates → Templates.

## Контейнеры: pct

`pct` управляет LXC на узле. Номер `200` ниже — CTID из работы, подставляется любой свободный.

Жизненный цикл:

```bash
pct list
pct status 200
pct start 200
pct shutdown 200
pct stop 200
pct reboot 200
pct suspend 200
pct resume 200
pct destroy 200
```

`shutdown` просит init завершиться. `stop` снимает контейнер сразу. `destroy` удаляет контейнер и его тома. `suspend` и `resume` замораживают процессы через CRIU. В документации пара помечена как экспериментальная, на защите чаще спрашивают start и stop.

Вход и команды внутри:

```bash
pct enter 200
pct exec 200 -- ip a
pct console 200
pct push 200 ./file /root/file
pct pull 200 /etc/hostname ./hostname
```

`enter` открывает оболочку в пространствах имён контейнера и не трогает его при `exit`. `exec` выполняет одну команду. `console` — консоль getty, из неё выходят через `Ctrl+A`, затем `Q`.

Создание тем же результатом, что мастер Create CT:

```bash
pct create 200 local:vztmpl/alpine-3.22-default_20250101_amd64.tar.xz \
  --hostname ct-test \
  --password 'секрет' \
  --unprivileged 1 \
  --rootfs local-lvm:2 \
  --cores 1 \
  --memory 256 \
  --net0 name=eth0,bridge=vmbr1,ip=10.10.10.20/24,gw=10.10.10.1 \
  --nameserver 1.1.1.1 \
  --ostype alpine
```

Пароль в отчёт и в общий скрипт не пишут. Интерактивный запрос пароля: `--password` без значения, утилита спросит сама.

Конфиг, правка, диск, снимок:

```bash
pct config 200
pct pending 200
pct set 200 --memory 512 --cores 2 --onboot 1
pct set 200 --net0 name=eth0,bridge=vmbr1,ip=10.10.10.20/24,gw=10.10.10.1
pct set 200 --nameserver 1.1.1.1
pct resize 200 rootfs +1G
pct snapshot 200 before-lab
pct listsnapshot 200
pct rollback 200 before-lab
pct delsnapshot 200 before-lab
pct clone 200 201 --hostname ct-copy
pct template 200
pct mount 200
pct unmount 200
pct df 200
pct fsck 200
pct fstrim 200
pct unlock 200
```

`pending` показывает значения, которые применятся после перезапуска. `mount` монтирует корневую ФС остановленного контейнера на узел, путь печатает команда. `template` превращает контейнер в шаблон, с него делают `clone`. `unlock` снимает замок после оборванной операции.

Файл конфигурации: `/etc/pve/lxc/200.conf`.

## Виртуальные машины: qm

`qm` управляет QEMU/KVM. VMID `100` из работы.

Жизненный цикл:

```bash
qm list
qm status 100
qm start 100
qm shutdown 100
qm stop 100
qm reset 100
qm reboot 100
qm suspend 100
qm resume 100
qm destroy 100
```

`shutdown` посылает гостю ACPI, гость завершает систему сам. `stop` обрывает QEMU, как снятие питания. `reset` — аппаратный сброс. `reboot` просит гостя перезагрузиться. `suspend` замораживает ВМ в памяти, `resume` продолжает её. `qm suspend 100 --todisk` записывает память на диск и останавливает процесс, следующее включение поднимает её с того же места. `destroy` удаляет конфиг и диски, которые в нём указаны. `--purge` дополнительно убирает этот VMID из заданий резервного копирования, репликации и HA.

Создание, близкое к мастеру:

```bash
qm create 100 \
  --name AnkudinovKirill \
  --memory 2048 \
  --sockets 1 \
  --cores 1 \
  --cpu x86-64-v2-AES \
  --ostype l26 \
  --scsihw virtio-scsi-single \
  --scsi0 local-lvm:32 \
  --ide2 local:iso/debian-13.8.0-amd64-netinst.iso,media=cdrom \
  --boot order=ide2 \
  --net0 virtio,bridge=vmbr1,firewall=0
```

После установки привод убирают и грузятся с диска:

```bash
qm set 100 --ide2 none,media=cdrom
qm set 100 --boot order=scsi0
qm set 100 --delete ide2
```

Конфиг и частые правки:

```bash
qm config 100
qm pending 100
qm set 100 --memory 4096 --cores 2 --name AnkudinovKirill
qm set 100 --onboot 1
qm set 100 --agent enabled=1
qm set 100 --net0 virtio,bridge=vmbr1,firewall=0
qm set 100 --ipconfig0 ip=10.10.10.10/24,gw=10.10.10.1
```

`--ipconfig0` относится к cloud-init, установщик Debian его не читает. В работе адрес прописывают в установщике гостя. Агент QEMU (`--agent`) нужен, чтобы узел видел IP гостя и выполнял `qm guest`.

Диск:

```bash
qm disk resize 100 scsi0 +8G
qm disk move 100 scsi0 local-lvm
qm disk import 100 /path/disk.qcow2 local-lvm
qm disk unlink 100 --idlist unused0
qm disk rescan
```

В госте после увеличения раздела файловую систему растягивают отдельно (`growpart`, `resize2fs`). `import` кладёт готовый образ в хранилище и подключает его к ВМ.

Снимки, клон, шаблон, перенос:

```bash
qm snapshot 100 before-lab --description "до правки"
qm listsnapshot 100
qm rollback 100 before-lab
qm delsnapshot 100 before-lab
qm clone 100 101 --name AnkudinovCopy --full
qm template 100
qm migrate 100 pve2 --online
```

`--full` копирует диски. Без него клон на LVM-thin связан со снимком исходной машины. `template` запрещает запуск и служит источником клонов. `migrate` в этой работе некуда: узел один.

Консоль и гость:

```bash
qm terminal 100
qm monitor 100
qm sendkey 100 ctrl-alt-del
qm vncproxy 100
qm guest cmd 100 network-get-interfaces
qm guest exec 100 -- ip -br address
qm guest passwd 100 root
qm wait 100
```

`terminal` — последовательная консоль, если она есть у гостя. Экран установки в работе открывают noVNC из веб-интерфейса, не `qm terminal`. `monitor` — отладочная консоль QEMU. `guest` работает, только когда в госте запущена служба `qemu-guest-agent`. `wait` ждёт выхода ВМ из состояния running.

Файл конфигурации: `/etc/pve/qemu-server/100.conf`.

Полезные ключи `qm set` / `qm create`, если попросят объяснить строку конфига:

| Ключ | Смысл |
|---|---|
| `memory` | ОЗУ в МиБ |
| `cores`, `sockets` | число ядер и сокетов |
| `cpu` | тип процессора, который видит гость |
| `ostype` | `l26` — Linux |
| `scsi0`, `virtio0`, `ide0`, `sata0` | диск на выбранной шине |
| `ide2 ... media=cdrom` | привод |
| `boot` | порядок загрузки |
| `net0` | модель, мост, VLAN, firewall, MAC |
| `onboot` | запускать при старте узла |
| `agent` | канал qemu-guest-agent |
| `nameserver`, `searchdomain` | для cloud-init |

## Хранилища: pvesm

```bash
pvesm status
pvesm list local
pvesm list local-lvm
pvesm path local:iso/debian-13.8.0-amd64-netinst.iso
pvesm add dir backup --path /mnt/backup --content backup
pvesm set local --content iso,vztmpl,backup,snippets,import
pvesm remove backup
pvesm scan nfs 10.10.10.254
pvesm alloc local-lvm 100 vm-100-disk-1 32G
pvesm free local-lvm:vm-100-disk-1
```

ISO через API, если веб-интерфейс недоступен: файл кладут в `/var/lib/vz/template/iso/`. Шаблон контейнера после `pveam download` лежит в `/var/lib/vz/template/cache/`.

## Резервные копии

```bash
vzdump 100 --storage local --mode snapshot --compress zstd
vzdump 200 --storage local --mode stop --compress zstd
vzdump 100 200 --mode snapshot
qmrestore /var/lib/vz/dump/vzdump-qemu-100-....vma.zst 110
pct restore 210 /var/lib/vz/dump/vzdump-lxc-200-....tar.zst
```

`--mode snapshot` снимает копию без остановки, хранилище должно уметь снимок. `--mode suspend` замораживает гостя на время копии. `--mode stop` выключает гостя, копия согласована. Восстановление создаёт новую ВМ или контейнер с указанным ID.

## Узел, пользователи, API

Службы узла:

```bash
systemctl status pve-cluster pvedaemon pveproxy pvestatd
systemctl restart pveproxy
journalctl -u pveproxy -n 50 --no-pager
pveversion -v
```

Веб-интерфейс не открывается при живом ping — смотрят, слушает ли `pveproxy` порт 8006: `ss -tlnp | grep 8006`.

Пользователи и права:

```bash
pveum user list
pveum user add student@pve --password 'секрет'
pveum aclmod / --users student@pve --roles PVEVMAdmin
pveum role list
```

Realm `@pam` — системные пользователи Linux, так входит `root`. Realm `@pve` — пользователи, заведённые в Proxmox.

Тот же API, что у веб-интерфейса:

```bash
pvesh get /nodes
pvesh get /nodes/pve/qemu
pvesh get /nodes/pve/lxc
pvesh get /nodes/pve/qemu/100/status/current
pvesh create /nodes/pve/qemu/100/status/start
pvesh create /nodes/pve/lxc/200/status/start
pvesh get /nodes/pve/network
```

Кластер в работе не собирают. Если спросят команды: `pvecm status`, `pvecm create lab`, `pvecm add <адрес-узла>`, `pvecm nodes`.

Остановить или поднять всех гостей узла: `pvenode stopall`, затем `pct start` / `qm start`, либо включённый у гостя `onboot` и перезагрузка узла.

## Где лежат файлы

| Путь | Что внутри |
|---|---|
| `/etc/network/interfaces` | мосты и адреса узла |
| `/etc/sysctl.d/99-pve-lab.conf` | `ip_forward` |
| `/etc/pve/qemu-server/100.conf` | ВМ Debian |
| `/etc/pve/lxc/200.conf` | контейнер Alpine |
| `/etc/pve/storage.cfg` | хранилища |
| `/etc/pve/user.cfg` | пользователи и права |
| `/etc/pve/datacenter.cfg` | параметры дата-центра |
| `/var/lib/vz/template/iso/` | ISO на хранилище `local` |
| `/var/lib/vz/template/cache/` | шаблоны контейнеров |
| `/var/lib/vz/dump/` | архивы `vzdump` на `local` |

## Команды внутри гостей

Debian, VM `100`:

```bash
ip -br address
ip route
ping -c 4 10.10.10.1
ping -c 4 77.88.8.8
ping -c 4 ya.ru
ping -c 4 10.10.10.20
apt update
apt install -y traceroute openssh-server
traceroute 77.88.8.8
systemctl enable --now ssh
systemctl status ssh --no-pager
ss -tlnp | grep ':22'
```

Поменять адрес уже установленной системы, если спросят, где он записан: `/etc/network/interfaces` у классического ifupdown или `nmcli` / файл в `/etc/systemd/network/`, смотря чем ставили сеть. В установщике работы адрес задаётся вручную на этапе IPv4 и попадает в конфиг, который выбрал установщик.

Alpine, контейнер `200`:

```bash
ip a
ip route
ping -c 4 10.10.10.1
ping -c 4 77.88.8.8
ping -c 4 ya.ru
ping -c 4 10.10.10.10
apk add --no-cache traceroute
traceroute 77.88.8.8
exit
```

С Fedora:

```bash
ping -c 4 10.10.10.1
ping -c 4 10.10.10.10
ssh ПОЛЬЗОВАТЕЛЬ@10.10.10.10
whoami
hostname -I
sudo firewall-cmd --zone=trusted --add-interface=vboxnet0
```

Последняя команда нужна, только если ping до `10.10.10.1` проходит, а браузер на `:8006` молчит из-за firewalld.

## Короткие сценарии

Запустить обоих гостей и проверить, что они на `vmbr1`:

```bash
qm start 100
pct start 200
qm status 100
pct status 200
qm config 100 | grep net
pct config 200 | grep net
```

Войти в Alpine и пингануть Debian:

```bash
pct exec 200 -- ping -c 4 10.10.10.10
```

Поменять контейнеру память без мастера:

```bash
pct set 200 --memory 512
pct reboot 200
```

Снимок перед рискованной правкой и откат:

```bash
qm snapshot 100 before-lab
qm rollback 100 before-lab
```

Показать, что NAT на месте после перезагрузки узла:

```bash
sysctl net.ipv4.ip_forward
iptables -t nat -S POSTROUTING
ip -br address show vmbr0
ip -br address show vmbr1
```
