extends RefCounted

# One texel per metre. The toroidal cache only probes newly entered rows
# and columns, independent of the camera direction and player floor.
const WIDTH := 28
var heights := Image.create(WIDTH,WIDTH,false,Image.FORMAT_RF)
var texture := ImageTexture.create_from_image(heights)
var corner := Vector2i(100000,100000)
var ray := PhysicsRayQueryParameters3D.new()

func update(player: CharacterBody3D) -> void:
	var p := player.global_position
	var next := Vector2i(floori(p.x),floori(p.z))-Vector2i.ONE*(WIDTH/2)
	if next == corner:
		return
	var shift := next-corner
	var space := player.get_world_3d().direct_space_state
	ray.exclude = [player.get_rid()]
	ray.collision_mask = 1
	# Fill the entering rows, then only the new columns on shared rows.
	var columns := mini(absi(shift.x),WIDTH)
	var first := next.x if shift.x < 0 else next.x+WIDTH-columns
	for z in range(next.y,next.y+WIDTH):
		var shared := z >= corner.y and z < corner.y+WIDTH
		if shared and columns == 0:
			continue
		var x0 := first if shared else next.x
		var count := columns if shared else WIDTH
		for x in range(x0,x0+count):
			ray.from = Vector3(x+.5,40,z+.5)
			ray.to = Vector3(x+.5,-3,z+.5)
			var hit := space.intersect_ray(ray)
			var y: float = -3 if hit.is_empty() else hit.position.y
			heights.set_pixel(posmod(x,WIDTH),posmod(z,WIDTH),Color(y,0,0))
	texture.update(heights)
	corner = next
