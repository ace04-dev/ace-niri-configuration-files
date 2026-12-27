from PIL import Image, ImageDraw, ImageFont

font_path = "/usr/share/fonts/NerdFonts/ttf/Symbols/SymbolsNerdFont-Regular.ttf"
size = 18

icons = [
    ("󰮯", "#f9e2af"),
    ("󰊠", "#a6e3a1"),
    ("󰊠", "#89b4fa"),
    ("󰊠", "#f38ba8"),
    ("󰊠", "#94e2d5"),
    ("󰊠", "#cba6f7"),
    ("󰊠", "#bac2de"),
]

font = ImageFont.truetype(font_path, size)
image = Image.new("RGBA", (len(icons) * 24, 24), (0, 0, 0, 0))
draw = ImageDraw.Draw(image)

for i, (char, color) in enumerate(icons):
    draw.text((i * 24, 0), char, font=font, fill=color)

image.save("/tmp/fastfetch-icons.png")
print("Done! Created larger icons.")
