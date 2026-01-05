extends Node
class_name NoiseGenerator

var noise: FastNoiseLite

func _init():
	noise = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.frequency = 0.0018 # Corrisponde a NOISE_SCALE 550
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
