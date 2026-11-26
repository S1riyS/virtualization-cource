lxc launch ubuntu:24.04 c3
lxc file pull c3/etc/hostname ./hostname-from-c3
cat hostname-from-c3
