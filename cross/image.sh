# The container the steps run in, named for what it is made from.
image=sente-cross:$(shasum -a 256 cross/Containerfile | cut -c1-12)
