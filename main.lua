meta = {
    name = "Mod Jam 2 - Orbital Pack",
    version = "1.1",
    author = "JawnGC",
    description = "Adds a backpack item that allows the player to spawn orbitals."
}

local sound = require('play_sound')
ce = require("custom_entities")

ce.init()

local pack_tex_def = TextureDefinition.new()
pack_tex_def.width = 512
pack_tex_def.height = 128
pack_tex_def.tile_width = 128
pack_tex_def.tile_height = 128
pack_tex_def.texture_path = "Data/Textures/orbital_pack.png"
local ORBITAL_PACK_TEXTURE = define_texture(pack_tex_def)

local orb_tex_def = TextureDefinition.new()
orb_tex_def.width = 128
orb_tex_def.height = 128
orb_tex_def.tile_width = 128
orb_tex_def.tile_height = 128
orb_tex_def.texture_path = "Data/Textures/orb_kunai.png"
local ORB_TEXTURE = define_texture(orb_tex_def)

local ORBITAL_COUNT = 3
local ORBITAL_SPEED = 0.05
local ORBITAL_RADIUS = 1.5
local ORBITAL_SHOT_SPEED = 0.3
local PACK_COOLDOWN = 300

local IGNORED_MONSTERS = {
	[ENT_TYPE.MONS_ROBOT] = true,
	[ENT_TYPE.MONS_MAGMAMAN] = true,
	[ENT_TYPE.MONS_CRITTERDUNGBEETLE] = true,
	[ENT_TYPE.MONS_CRITTERBUTTERFLY] = true,
	[ENT_TYPE.MONS_CRITTERSNAIL] = true,
	[ENT_TYPE.MONS_CRITTERFISH] = true,
	[ENT_TYPE.MONS_CRITTERANCHOVY] = true,
	[ENT_TYPE.MONS_CRITTERCRAB] = true,
	[ENT_TYPE.MONS_CRITTERLOCUST] = true,
	[ENT_TYPE.MONS_CRITTERPENGUIN] = true,
	[ENT_TYPE.MONS_CRITTERFIREFLY] = true,
	[ENT_TYPE.MONS_CRITTERDRONE] = true,
	[ENT_TYPE.MONS_CRITTERSLIME] = true,
	[ENT_TYPE.MONS_PET_TUTORIAL] = true,
	[ENT_TYPE.MONS_PET_DOG] = true,
	[ENT_TYPE.MONS_PET_CAT] = true,
	[ENT_TYPE.MONS_PET_HAMSTER] = true,
	[ENT_TYPE.MONS_MEGAJELLYFISH] = true,
	[ENT_TYPE.MONS_MEGAJELLYFISH_BACKGROUND] = true,
	[ENT_TYPE.MONS_WITCHDOCTORSKULL] = true,
	[ENT_TYPE.MONS_GHIST] = true,
	[ENT_TYPE.MONS_GHIST_SHOPKEEPER ] = true,
	[ENT_TYPE.MONS_GHOST] = true,
	[ENT_TYPE.MONS_GHOST_MEDIUM_SAD] = true,
	[ENT_TYPE.MONS_GHOST_MEDIUM_HAPPY] = true,
	[ENT_TYPE.MONS_GHOST_SMALL_ANGRY] = true,
	[ENT_TYPE.MONS_GHOST_SMALL_SAD] = true,
	[ENT_TYPE.MONS_GHOST_SMALL_SURPRISED] = true,
	[ENT_TYPE.MONS_GHOST_SMALL_HAPPY] = true,
	[ENT_TYPE.MONS_APEP_HEAD] = true,
	[ENT_TYPE.MONS_APEP_BODY] = true,
	[ENT_TYPE.MONS_APEP_TAIL] = true,
	[ENT_TYPE.MONS_OSIRIS_HAND] = true,
	[ENT_TYPE.MONS_HUNDUN] = true,
	[ENT_TYPE.MONS_HUNDUN_BIRDHEAD] = true,
	[ENT_TYPE.MONS_HUNDUN_SNAKEHEAD] = true
}

local MOUNT_TARGETS = {
	[ENT_TYPE.MOUNT_TURKEY] = true,
	[ENT_TYPE.MOUNT_ROCKDOG] = true,
	[ENT_TYPE.MOUNT_AXOLOTL] = true,
	[ENT_TYPE.MOUNT_QILIN] = true
}

local ALLOWED_SHOPS = {
	ce.SHOP_TYPE.GENERAL_STORE,
	ce.SHOP_TYPE.WEAPON_SHOP,
	ce.SHOP_TYPE.SPECIALTY_SHOP,
	ce.SHOP_TYPE.HIRED_HAND_SHOP,
	ce.SHOP_TYPE.TUN,
	ce.SHOP_TYPE.DICESHOP,
	ce.SHOP_TYPE.TUSKDICESHOP
}

local orbital_pack_id = ce.new_custom_backpack(
	-- set_func
	function(ent, t_data, c_id)
		local c_data = {}
		ce.set_entity_info_from_custom_id(ent, c_id)
		
		c_data.orbitals = {}
		c_data.angle = 0
		c_data.cooldown = 0
		c_data.prev_whip_pressed = false
		c_data.trigger = false
		
		return c_data
	end,
	
	-- update_func
	function(ent, c_data, holder)
		local frame_delta
		if c_data.cooldown == 0 then
			frame_delta = 0
		elseif c_data.cooldown > 0 then
			frame_delta = 1
		end
		
		if c_data.cooldown > 0 then
			c_data.cooldown = c_data.cooldown - 1
		end
		
		ent:set_texture(ORBITAL_PACK_TEXTURE)
		if holder ~= nil and ((holder.state == CHAR_STATE.CLIMBING and (holder.animation_frame < 64 or holder.animation_frame > 69)) or 
						     (holder.state == CHAR_STATE.ENTERING and holder.animation_frame >= 80 and holder.animation_frame <= 91) or 
						     (holder.state == CHAR_STATE.EXITING and holder.animation_frame >= 80 and holder.animation_frame <= 91)) then
			ent.animation_frame = 2 + frame_delta
		else
			ent.animation_frame = 0 + frame_delta
		end
		
		if holder ~= nil and holder.health == 0 then
			if #c_data.orbitals > 0 then
				for _, orb_data in ipairs(c_data.orbitals) do
					local orb = get_entity(orb_data.uid)
					orb:destroy()
				end
				c_data.orbitals = {}
				c_data.cooldown = PACK_COOLDOWN
			end
		end
		
		if c_data.trigger and holder ~= nil then
			c_data.trigger = false
			
			-- Shoot orbitals
			if #c_data.orbitals > 0 then
				local orb_data = table.remove(c_data.orbitals, 1)
				local orb_uid = orb_data.uid
				local orb = get_entity(orb_uid)
				
				local holder_x, holder_y, holder_l = get_position(holder.uid)
				
				if orb ~= nil then
					orb.last_owner_uid = holder.uid
					local facing_left = test_flag(holder.flags, ENT_FLAG.FACING_LEFT)
					
					-- Orb projectiles start from in front of the player and fly straight
					local x
					local vx
					if facing_left then
						x = holder_x - 0.5
						vx = -ORBITAL_SHOT_SPEED
					else
						x = holder_x + 0.5
						vx = ORBITAL_SHOT_SPEED
					end
					local y = holder_y
					local vy = 0
					
					move_entity(orb_uid, x, y, vx, vy, holder_l)
					orb.flags = clr_flag(orb.flags, ENT_FLAG.PASSES_THROUGH_EVERYTHING)
					sound.play_sound(VANILLA_SOUND.SHARED_TOSS, holder.uid)
					
					-- Destroy orb when it hits something
					local cb
					cb = set_post_statemachine(orb_uid, function(ent)
						local hitbox = get_hitbox(orb_uid)
						local hit_ents = get_entities_overlapping_hitbox(ENT_TYPE.ITEM_LASERBEAM, 0, hitbox, orb.layer)
						if #hit_ents > 0 then
							orb.velocityx = -orb.velocityx
						end
						
						hit_ents = get_entities_overlapping_hitbox(0, MASK.MONSTER | MASK.MOUNT, hitbox, orb.layer)
						if #hit_ents > 0 then
							for _, hit_uid in ipairs(hit_ents) do
								local hit_ent = get_entity(hit_uid)
								
								if hit_ent ~= nil and (not IGNORED_MONSTERS[hit_ent.type.id]) then
									if hit_ent.overlay ~= nil and ((hit_ent.overlay.type.search_flags & MASK.MOUNT) ~= 0) then
										hit_ent = hit_ent.overlay
									end
									
									orb.last_owner_uid = holder.uid
									if orb.velocityx < 0 then
										hit_ent:damage(orb_uid, 1, 60, -0.2, 0.05, 60)
									else
										hit_ent:damage(orb_uid, 1, 60, 0.2, 0.05, 60)
									end

									clear_callback(cb)
									generate_world_particles(PARTICLEEMITTER.ITEM_CRUSHED_SPARKS, orb_uid)
									ent:destroy()
								end
							end
						elseif math.abs(orb.velocityx) < ORBITAL_SHOT_SPEED then
							clear_callback(cb)
							generate_world_particles(PARTICLEEMITTER.ITEM_CRUSHED_SPARKS, orb_uid)
							ent:destroy()
						end
					end)
				end
				
				if #c_data.orbitals == 0 then
					c_data.cooldown = PACK_COOLDOWN
				end
				
			elseif c_data.cooldown == 0 and holder ~= nil then -- Summon new orbs
				local holder_x, holder_y, holder_l = get_position(holder.uid)
				local step = (math.pi * 2) / ORBITAL_COUNT
				sound.play_sound(VANILLA_SOUND.SHARED_TELEPORT, holder.uid)
				
				for i = 1, ORBITAL_COUNT do
					local orb_uid = spawn_entity(ENT_TYPE.ITEM_ROCK, holder_x, holder_y, holder_l, 0, 0)
					generate_world_particles(PARTICLEEMITTER.TELEPORTEFFECT_GREENSPARKLES, orb_uid)
					
					local orb = get_entity(orb_uid)
					orb:set_texture(ORB_TEXTURE)
					orb.hitboxx = 0.3
					orb.hitboxy = 0.125
					orb.offsety = -0.125
					orb.flags = set_flag(orb.flags, ENT_FLAG.NO_GRAVITY)
					orb.flags = set_flag(orb.flags, ENT_FLAG.PASSES_THROUGH_EVERYTHING)
					orb.flags = clr_flag(orb.flags, ENT_FLAG.PICKUPABLE)
					orb.flags = clr_flag(orb.flags, ENT_FLAG.INTERACT_WITH_WATER)
					table.insert(c_data.orbitals, {uid = orb_uid, offset = i * step})
				end
			end
		end

		-- Orbits
		if holder ~= nil and #c_data.orbitals > 0 then
			c_data.angle = c_data.angle + ORBITAL_SPEED
			local holder_x, holder_y, holder_l = get_position(holder.uid)
			local facing_left = test_flag(holder.flags, ENT_FLAG.FACING_LEFT)
			for i = #c_data.orbitals, 1, -1 do
				local orb_data = c_data.orbitals[i]
				local orb_uid = orb_data.uid
				local orb = get_entity(orb_uid)
						
				if orb ~= nil then
					if facing_left then
						orb.flags = clr_flag(orb.flags, ENT_FLAG.FACING_LEFT)
					else
						orb.flags = set_flag(orb.flags, ENT_FLAG.FACING_LEFT)
					end
					
					local offset_angle = c_data.angle + orb_data.offset
					local target_x = holder_x + math.cos(offset_angle) * ORBITAL_RADIUS
					local target_y = holder_y + math.sin(offset_angle) * ORBITAL_RADIUS
							
					move_entity(orb_uid, target_x, target_y, 0, 0, holder_l)
					orb.velocityx = 0
					orb.velocityy = 0
							
					local hitbox = get_hitbox(orb_uid)
					local hit_ents = get_entities_overlapping_hitbox(0, MASK.MONSTER | MASK.MOUNT, hitbox, holder_l)
					local hit_valid_target = false
							
					if #hit_ents > 0 then
						for _, hit_uid in ipairs(hit_ents) do
							local hit_ent = get_entity(hit_uid)
							
							local is_mons_overlay = false
							if hit_ent ~= nil and not IGNORED_MONSTERS[hit_ent.type.id] then
								if hit_ent.overlay ~= nil and ((hit_ent.overlay.type.search_flags & MASK.MOUNT) ~= 0) then
									hit_ent = hit_ent.overlay
									is_mons_overlay = true
								end
								hit_valid_target = true
							end
							if hit_ent ~= nil and MOUNT_TARGETS[hit_ent.type.id] and hit_ent.tamed then
								hit_valid_target = false
							end
							if hit_ent ~= nil and MOUNT_TARGETS[hit_ent.type.id] and is_mons_overlay then
								hit_valid_target = true
							end
							
							if hit_valid_target then
								local hit_x, hit_y, hit_l = get_position(hit_uid)
								local dx = hit_x - holder_x
								local dy = hit_y - holder_y
								local dist = math.sqrt((dx * dx) + (dy * dy))
								
								if dist == 0 then
									dist = 0.0001
								end
								
								local speed = 0.2
								local vx = (dx / dist) * speed
								local vy = (dy / dist) * speed
								
								orb.last_owner_uid = holder.uid
								hit_ent:damage(orb_uid, 1, 60, vx, vy, 60)
							end
						end
						
						if hit_valid_target then
							generate_world_particles(PARTICLEEMITTER.ITEM_CRUSHED_SPARKS, orb_uid)
							orb:destroy()
							table.remove(c_data.orbitals, i)
						end		
						if #c_data.orbitals == 0 then
							c_data.cooldown = PACK_COOLDOWN
						end
					end
				else
					table.remove(c_data.orbitals, i)
				end
			end
		end

		-- Destroy orbs if player is not wearing the pack
		if holder == nil and #c_data.orbitals > 0 then
			for _, orb_data in ipairs(c_data.orbitals) do
				local orb = get_entity(orb_data.uid)
				if orb then orb:destroy() end
			end
			c_data.orbitals = {}
			c_data.cooldown = PACK_COOLDOWN
		end
	end,
	
	true
)

ce.add_custom_entity_info(orbital_pack_id, "Orbital Pack", ORBITAL_PACK_TEXTURE, 0, 9000, 1000)

local shop_orbital_pack_id = ce.new_custom_purchasable_back(
	function(ent, data)
		ce.set_entity_info_from_custom_id(ent, orbital_pack_id)
		return data
	end,
	function(ent) end,
		orbital_pack_id,
	true
)

ce.add_custom_shop_chance(shop_orbital_pack_id, ce.CHANCE.LOW, ALLOWED_SHOPS, true)

set_callback(function()
	if state.screen == SCREEN.TRANSITION then return end -- No input during transition between levels
	
	for _, p in ipairs(players) do
		local backitem_uid = p:worn_backitem()
		
		if backitem_uid ~= -1 then
			local c_data = ce.get_custom_entity(backitem_uid, orbital_pack_id)
			
			if c_data ~= nil then
				local slot = p.inventory.player_slot
				local inputs
					
				inputs = state.player_inputs.player_slots[slot].buttons_gameplay

				if inputs ~= nil then
					local whip_pressed = test_flag(inputs, INPUT_FLAG.WHIP)
					local whip_just_pressed = whip_pressed and not c_data.last_whip_pressed
					c_data.last_whip_pressed = whip_pressed
					
					-- Determine the type of overlay of the player
					-- Pack can be used while climbing
					-- Pack cannot be used while on mount
					local on_mount = false
					if p.overlay ~= nil then
						local flags = p.overlay.type.search_flags
						if (flags & MASK.MOUNT ~= 0) or (flags & MASK.MONSTER ~= 0) then
							on_mount = true
						end
					end
					
					local down_pressed = test_flag(inputs, INPUT_FLAG.DOWN)
					local can_activate = (p.health > 0) and (p.stun_timer == 0) and 
										 (p.state ~= CHAR_STATE.ENTERING) and (p.state ~= CHAR_STATE.EXITING) and (p.state ~= CHAR_STATE.HANGING) and
										 (p.holding_uid == -1) and -- Prioritize use of held item
										 (not (down_pressed and p.standing_on_uid ~= -1)) and -- Helps prevent pack use while trying to pick up an item
										 (not on_mount) -- Prioritize mount attacks
										 
					if can_activate and (#c_data.orbitals > 0 or c_data.cooldown == 0) then
					
						-- if whip_pressed then
							-- inputs = clr_flag(inputs, INPUT_FLAG.WHIP)
						-- end

						if whip_just_pressed then
							c_data.trigger = true
						end
					
					end
				end
			end
		end
	end
end, ON.PRE_UPDATE)

ce.add_custom_entity_crust_chance(orbital_pack_id, 0.01)