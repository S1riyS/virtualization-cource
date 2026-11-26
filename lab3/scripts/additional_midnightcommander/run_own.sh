cd "$(dirname "$0")"
docker build -t lab3-midnight-commander .
docker run -it --rm --name lab3-midnight-commander -v "$(pwd):/work" lab3-midnight-commander
