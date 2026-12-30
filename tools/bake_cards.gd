extends SceneTree
# Renders scanned plants to card textures (albedo+alpha, normal). Needs a window: godot --path . -s tools/bake_cards.gd -- <models dir> <out dir>
var ALB := "shader_type spatial; render_mode unshaded, cull_disabled; uniform sampler2D t:source_color,filter_linear_mipmap; uniform sampler2D am; uniform bool sep=false; uniform float cut=0.4; uniform vec3 c=vec3(0.); uniform float r=1e5; varying vec3 wp; void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;} void fragment(){ vec4 a=texture(t,UV); if(a.a<cut||distance(wp,c)>r) discard; ALBEDO=a.rgb; }"
var NOR := "shader_type spatial; render_mode unshaded, cull_disabled; uniform sampler2D t:source_color,filter_linear_mipmap; uniform float cut=0.4; uniform vec3 c=vec3(0.); uniform float r=1e5; varying vec3 wp; void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;} void fragment(){ vec4 a=texture(t,UV); if(a.a<cut||distance(wp,c)>r) discard; vec3 n=normalize(NORMAL); if(n.z<0.) n=-n; ALBEDO=pow(n*.5+.5,vec3(2.2)); }"
func _initialize() -> void: go()
func load_gltf(p:String) -> Node3D:
	var d:=GLTFDocument.new(); var s:=GLTFState.new()
	var e:=d.append_from_file(p,s)
	if e!=OK: push_error("load "+p); return null
	return d.generate_scene(s)
func go() -> void:
	var a:=OS.get_cmdline_user_args(); var src:=a[0]; var out:=a[1]
	var vp:=SubViewport.new(); vp.size=Vector2i(2048,2048); vp.transparent_bg=true; vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS; vp.own_world_3d=true
	root.add_child(vp)
	var cam:=Camera3D.new(); cam.projection=Camera3D.PROJECTION_ORTHOGONAL; cam.near=.01; cam.far=60; vp.add_child(cam); cam.current=true
	# name, model, node substring, view yaw, pitch, clip centre (fraction of aabb) and radius (m, 0 none)
	var jobs:=[
	["pine0","pine_sapling_small","small_a",0,0,null,0.],["pine1","pine_sapling_small","small_b",40,0,null,0.],["pine2","pine_sapling_small","small_c",80,0,null,0.],["pine3","pine_sapling_small","small_a",20,-80,null,0.],
	["oak0","island_tree_01","",0,-10,Vector3(.5,.86,.5),.62],["oak1","island_tree_01","",90,-15,Vector3(.75,.62,.5),.62],["oak2","island_tree_01","",200,0,Vector3(.3,.66,.4),.62],["oak3","island_tree_01","",0,-80,Vector3(.5,.85,.45),.68],
	["fir0","fir_sapling","sapling_a",0,0,null,0.],["fir1","fir_sapling","sapling_b",60,0,null,0.],
	["shrub0","searsia_lucida","lucida_a",0,0,null,0.],["shrub1","searsia_lucida","lucida_c",70,0,null,0.],["shrub2","searsia_burchellii","small",0,0,null,0.],["shrub3","searsia_burchellii","medium",0,0,null,0.],
	["shrub4","othonna_cerarioides","ides_a",0,0,null,0.],["shrub5","othonna_cerarioides","ides_c",0,0,null,0.],["shrub6","wild_rooibos_bush","bush_a",0,0,null,0.],["shrub7","wild_rooibos_bush","bush_b",50,0,null,0.],
	["grass0","grass_medium_02","_e",0,0,null,0.],["grass1","grass_medium_02","_d",30,0,null,0.],["grass2","grass_medium_01","tall_a",0,0,null,0.],["grass3","grass_medium_02","_b",0,0,null,0.]]
	var info:={}; var cache:={}
	for j in jobs:
		if not cache.has(j[1]):
			for k in cache: cache[k].queue_free()
			cache={}; var n:=load_gltf("%s/%s/%s.gltf"%[src,j[1],j[1]]); vp.add_child(n); cache[j[1]]=n
		var node:Node3D=cache[j[1]]; var bb:=AABB(); var first:=true; var ms:Array=node.find_children("*","MeshInstance3D",true,false)
		var used:=[]
		for m in ms:
			m.visible = j[2]=="" or String(m.name).contains(j[2])
			if m.visible:
				used.append(m); m.position=Vector3.ZERO; var b:AABB=m.global_transform*m.get_aabb()
				bb=b if first else bb.merge(b); first=false
		if used.is_empty(): print("no nodes ",j[0]," ",ms.map(func(x):return x.name)); continue
		var c:=bb.get_center(); var half:float=max(bb.size.y,max(bb.size.x,bb.size.z))*.5*1.03
		if j[5]!=null: c=bb.position+bb.size*j[5]; half=j[6]*1.02
		var bs:=Basis.from_euler(Vector3(deg_to_rad(j[4]),deg_to_rad(j[3]),0)); cam.size=half*2; cam.global_transform=Transform3D(bs,c+bs.z*20.)
		for pass_ in 2:
			var sh:=Shader.new(); sh.code=ALB if pass_==0 else NOR
			for m in used:
				for i in m.mesh.get_surface_count():
					var o:=m.mesh.surface_get_material(i) as BaseMaterial3D; var sm:=ShaderMaterial.new(); sm.shader=sh
					sm.set_shader_parameter("t",o.albedo_texture); sm.set_shader_parameter("c",c); sm.set_shader_parameter("r",j[6] if j[6]>0. else 1e5)
					sm.set_shader_parameter("cut",.4 if o.transparency!=0 else 0.)
					m.set_surface_override_material(i,sm)
			for q in 3: await process_frame
			await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_png("%s/%s_%s.png"%[out,j[0],"a" if pass_==0 else "n"])
		info[j[0]]=[half*2,bb.size.x,bb.size.y]
		print(j[0]," ",half*2)
	FileAccess.open(out+"/info.json",FileAccess.WRITE).store_string(JSON.stringify(info)); quit()
