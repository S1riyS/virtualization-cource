# Показать информацию о пуле
lxc storage show My_AKK_fs

# Создать пул
lxc storage create test zfs
lxc storage show test

# Посмотреть локальные и удаленные образы
lxc image list
lxc image list ubuntu:
lxc remote list
