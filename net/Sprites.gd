extends RefCounted
## Palette-swapped sprites on a three-pixel grid. A robot's display, aerial,
## hands and jet wake are drawn separately to respond to lock contention.

const HOOD := [
	"       #########       ",
	"     ##ahhhhhhha##     ",
	"    #ahhmmaaaaamma#    ",
	"   #ahmaaaaaassssma#   ",
	"   #hmaaaaassssssmma#  ",
	"  #hmaaaammmmmmmmmma#  ",
	"  #maaaamm##########a# ",
	"  #maaaam#dcvvvvvvvc#  ",
	"  #maaasm#dcccwwccwc#  ",
	"  #msssss#ddddddddd##  ",
	"  #msassss#dddddd##a#  ",
	"  ##sssassa#######sa#  ",
	" #aas#ssssssssssssaa#  ",
	"  #orrrrooooyyyyyyo#   ",
	"   #rrroooyyyywwyo#    ",
	"  ##s#rooooooorrr#     ",
	" #aaas#rrrrooaas#a#    ",
	" #ammass#roosvvs#ha#   ",
	" #shhmas#rosavcs#aa#   ",
	" #aaassss##saass##s#   ",
	"  #sasssm#ssssss#rs#   ",
	"  #s#hhaa#ahhmma#ss#   ",
	"  #s#raa##aaaass###    ",
	"  #a#ss##aaaasssaa#    ",
	" #ass###ssssssssssa#   ",
	" #sssss############    ",
	" ########              ",
]
const BOOT := [
	" #ssss# ",
	" #saas# ",
	"  #sas# ",
	" #aaas# ",
	" #ssaas#",
	" #hhaaa#",
	" #######",
]
const BOT := [
	"       ##########       ",
	"     ##hhhhhhhhhh##     ",
	"    #hhwwwwwwwwwwhh#    ",
	"   #hwwwwwllllllwwlh#   ",
	"  #hlwwwlllllllllllem#  ",
	"  #lwl############lem#  ",
	" #lwl#dddddddddddd#lm## ",
	" #lh#ddbbbbbbbbbbdd#me# ",
	" #lh#dbbbbbbbbbbbbd#em# ",
	" #lh#dbbbbbbbbbbbbd#em# ",
	" #le#dbbbbbbbbbbbbd#em# ",
	" #le#dbbbbbbbbbbbbd#em# ",
	" #em#ddbbbbbbbbbbdd#mm# ",
	"  #me#dddddddddddd#em#  ",
	"  ##me############em##  ",
	"    #mellllllllllemm#   ",
	"     ###mmmmmmmm###     ",
	"      #ahhhhhhham#      ",
	"      #malsllslma#      ",
	"      ##assssssa##      ",
	"        ########        ",
]
const MITT := [
	" ##  ",
	"#ll# ",
	"#wlm#",
	"#lem#",
	" #mm#",
	"  ## ",
]

var hood: Texture2D
var boot: Texture2D
var bots: Array = []
var mitts: Array = []
var glow: Texture2D

func _init(palette: Array):
	var ink := {
		"#": Color("050a1f"), "a": Color("384977"), "s": Color("1a2449"),
		"m": Color("5476a7"), "h": Color("99bdec"), "d": Color("042038"),
		"b": Color("060e20"), "c": Color("44feff"), "v": Color("00b3e8"),
		"w": Color("fffdf3"), "y": Color("ffc442"), "o": Color("fa7d22"),
		"r": Color("c53635")
	}
	hood = _raster(HOOD, ink)
	boot = _raster(BOOT, ink)
	for color in palette:
		ink.l = color
		ink.e = color.lerp(Color("203d67"), 0.42)
		ink.h = color.lerp(Color.WHITE, 0.63)
		ink.m = color.lerp(Color("142444"), 0.70)
		bots.append(_raster(BOT, ink))
		mitts.append(_raster(MITT, ink))
	var im := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	for x in 96:
		for y in 96:
			var d := Vector2(x-47.5, y-47.5).length() / 48.0
			im.set_pixel(x,y, Color(1, 1, 1, pow(maxf(1.0-d,0.0),2)))
	glow = ImageTexture.create_from_image(im)

func _raster(lines: Array, ink: Dictionary) -> Texture2D:
	var im := Image.create(lines[0].length(), lines.size(), false, Image.FORMAT_RGBA8)
	for y in lines.size():
		for x in lines[y].length():
			if lines[y][x] != " ":
				im.set_pixel(x, y, ink[lines[y][x]])
	return ImageTexture.create_from_image(im)
