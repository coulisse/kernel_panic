extends CanvasLayer

@onready var code_bg = $CodeBG
@onready var code_text = $CodeBG/CodeText

var _code_scroll_speed: float = 0.0
var _code_refresh_interval: float = 2.5
var _code_refresh_timer: float = 0.0
var _code_samples: Array = [
	[
		"// C - Core System",
		"#include <stdlib.h>",
		"#include <string.h>",
		"",
		"typedef struct {",
		"  float x, y;",
		"  float vx, vy;",
		"  int health;",
		"} Entity;",
		"",
		"void update_entity(Entity *e, float dt) {",
		"  e->x += e->vx * dt;",
		"  e->y += e->vy * dt;",
		"  if (e->health <= 0) {",
		"    free(e);",
		"  }",
		"}"
	],
	[
		"; ZX Spectrum Assembly",
		"ORG #8000",
		"ENTRY:",
		"  LD HL, #4000  ; Screen addr",
		"  LD DE, #4001",
		"  LD BC, #1AFF",
		"  LD A, 0",
		"  LD (HL), A",
		"  LDIR",
		"  JP GAME_LOOP",
		"GAME_LOOP:",
		"  LD A, (#FE)   ; Read keys",
		"  AND #1F",
		"  JR Z, GAME_LOOP",
		"  RET"
	],
	[
		"// Java - Collision Engine",
		"public class Physics {",
		"  private List<Entity> entities;",
		"  ",
		"  public void update(float dt) {",
		"    for (Entity e : entities) {",
		"      e.x += e.vx * dt;",
		"      e.y += e.vy * dt;",
		"      checkCollisions(e);",
		"    }",
		"  }",
		"  ",
		"  private void checkCollisions(Entity e) {",
		"    for (Entity other : entities) {",
		"      if (e.bounds.intersects(other.bounds)) {",
		"        onCollision(e, other);",
		"      }",
		"    }",
		"  }",
		"}"
	],
	[
		"// C# - Unity Renderer",
		"using UnityEngine;",
		"",
		"public class GameRenderer : MonoBehaviour {",
		"  private Camera mainCam;",
		"  private List<Sprite> sprites;",
		"  ",
		"  void OnRenderObject() {",
		"    foreach (var sprite in sprites) {",
		"      Graphics.DrawMesh(",
		"        sprite.mesh,",
		"        sprite.transform.localToWorldMatrix,",
		"        sprite.material, 0);",
		"    }",
		"  }",
		"}"
	],
	[
		"# Python - World Generator",
		"import random",
		"",
		"class RogueGenerator:",
		"  def __init__(self, seed):",
		"    random.seed(seed)",
		"    self.width = 256",
		"    self.height = 256",
		"  ",
		"  def generate(self, level):",
		"    difficulty = 1.0 + (level * 0.12)",
		"    enemies = int(10 * difficulty)",
		"    rooms = []",
		"    for i in range(5):",
		"      x = random.randint(0, self.width)",
		"      y = random.randint(0, self.height)",
		"      rooms.append((x, y))",
		"    return rooms"
	],
	[
		"       IDENTIFICATION DIVISION.",
		"       PROGRAM-ID. KERNEL-PANIC.",
		"       DATA DIVISION.",
		"       WORKING-STORAGE SECTION.",
		"       01 PLAYER-SCORE PIC 9(8) VALUE 0.",
		"       01 LEVEL-NUM PIC 99 VALUE 1.",
		"       01 MULTIPLIER PIC 9V99 VALUE 1.12.",
		"       PROCEDURE DIVISION.",
		"           ACCEPT LEVEL-NUM FROM STDIN.",
		"           IF LEVEL-NUM > 5 THEN",
		"               COMPUTE PLAYER-SCORE =",
		"                   PLAYER-SCORE * MULTIPLIER",
		"           END-IF.",
		"           DISPLAY PLAYER-SCORE.",
		"           STOP RUN."
	],
	[
		"//JCL - Job Control Language",
		"//MYJOB JOB (001,0001),'KERNEL PANIC',",
		"//        CLASS=A,MSGCLASS=X",
		"//STEP1 EXEC PGM=GAME",
		"//GAMEIN DD DSN=GAME.INPUT,",
		"//        DISP=(OLD,KEEP),",
		"//        UNIT=SYSDA",
		"//GAMEOUT DD DSN=GAME.OUTPUT,",
		"//        DISP=(NEW,CATLG),",
		"//        UNIT=SYSDA,",
		"//        SPACE=(TRK,(100,10))",
		"//SYSIN DD *",
		"RUN LEVEL=5",
		"DIFFICULTY=HIGH",
		"/*"
	],
	[
		"C Fortran - Scientific Computing",
		"      PROGRAM PARTICLE_SIM",
		"      IMPLICIT REAL*8(A-H,O-Z)",
		"      DIMENSION X(1000), Y(1000), VX(1000), VY(1000)",
		"      PARAMETER (DT=0.001, N=1000)",
		"      ",
		"      DO 100 T=1,10000",
		"        DO 50 I=1,N",
		"          X(I) = X(I) + VX(I)*DT",
		"          Y(I) = Y(I) + VY(I)*DT",
		"          VY(I) = VY(I) - 9.81*DT",
		"50      CONTINUE",
		"        CALL UPDATE_COLLISIONS",
		"100   CONTINUE",
		"      STOP",
		"      END"
	],
	[
		"-- Lua - Game Scripting",
		"local Game = {}",
		"Game.entities = {}",
		"Game.level = 1",
		"",
		"function Game:update(dt)",
		"  for i, entity in ipairs(self.entities) do",
		"    entity.x = entity.x + entity.vx * dt",
		"    entity.y = entity.y + entity.vy * dt",
		"    if entity.health <= 0 then",
		"      table.remove(self.entities, i)",
		"    end",
		"  end",
		"end",
		"",
		"function Game:onCollision(a, b)",
		"  a.health = a.health - b.damage",
		"end",
		"",
		"return Game"
	],
	[
		"10 REM KERNEL PANIC - RETRO GAME",
		"20 PRINT \"WELCOME TO KERNEL PANIC\"",
		"30 INPUT \"SELECT LEVEL: \"; L",
		"40 LET D = 1.0 + (L * 0.12)",
		"50 LET E = INT(10 * D)",
		"60 PRINT \"ENEMIES: \"; E",
		"70 FOR I = 1 TO E",
		"80   LET X = INT(RND() * 256)",
		"90   LET Y = INT(RND() * 256)",
		"100  LET H = 100 * D",
		"110  PRINT \"ENEMY \"; I; \" AT \"; X; \",\"; Y",
		"120 NEXT I",
		"130 PRINT \"PRESS SPACE TO START\"",
		"140 INPUT S$",
		"150 GOSUB 1000",
		"160 GOTO 30",
		"1000 REM GAME LOOP",
		"1010 RETURN"
	]
]


func _ready() -> void:
	randomize()
	_init_code_background()


func _process(delta: float) -> void:
	_update_code_background(delta)


func _init_code_background() -> void:
	if not code_text or not code_bg:
		return
	code_text.anchor_left = 0.0
	code_text.anchor_top = 0.0
	code_text.anchor_right = 1.0
	code_text.anchor_bottom = 1.0
	code_text.offset_left = 0
	code_text.offset_top = 0
	code_text.offset_right = 0
	code_text.offset_bottom = 0
	code_text.grow_horizontal = Control.GROW_DIRECTION_BOTH
	code_text.grow_vertical = Control.GROW_DIRECTION_BOTH
	_refresh_code_text()


func _refresh_code_text() -> void:
	if not code_text or not code_bg:
		return

	# Pick 2-3 random code samples to mix together
	var selected_samples: Array = []
	var sample_count = randi_range(2, 3)
	for i in range(sample_count):
		selected_samples.append(_code_samples[randi() % _code_samples.size()])

	var font_size = code_text.get_theme_font_size("normal_font_size")
	if font_size <= 0:
		font_size = 14
	var line_height = font_size + 4
	var target_lines = int(ceil(code_bg.size.y / line_height)) + 4

	var lines: Array[String] = []
	var sample_idx = 0
	var line_idx = 0

	# Build lines by cycling through selected samples
	while lines.size() < target_lines:
		var current_sample = selected_samples[sample_idx % selected_samples.size()]
		var code_line = current_sample[line_idx % current_sample.size()]
		lines.append(code_line)

		line_idx += 1

		# Move to next sample after cycling through all its lines
		if line_idx >= current_sample.size():
			line_idx = 0
			sample_idx += 1
			# Add blank line between samples
			if sample_idx < selected_samples.size():
				lines.append("")

	code_text.text = "\n".join(lines)


func _update_code_background(delta: float) -> void:
	if not code_text or not code_bg:
		return
	_code_refresh_timer += delta
	if _code_refresh_timer >= _code_refresh_interval:
		_code_refresh_timer = 0.0
		_refresh_code_text()

	code_text.position.y -= _code_scroll_speed * delta
	var content_height = code_text.get_content_height()
	var view_height = code_bg.size.y
	if code_text.position.y + content_height < 0:
		code_text.position.y = view_height
