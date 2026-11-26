docker pull blackvoidclub/midnight-commander
docker run -it --rm --name midnight-commander \
  -v "/home/s1riys/ITMO/virtualization-cource/lab3/scripts/additional_midnightcommander:/mnt/host" \
  -w /mnt/host \
  blackvoidclub/midnight-commander
