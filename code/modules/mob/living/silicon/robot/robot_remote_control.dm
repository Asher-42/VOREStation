// This file holds things required for remote borg control by an AI.

GLOBAL_LIST_EMPTY(available_ai_shells)
GLOBAL_LIST_EMPTY(available_protean_shells)

/mob/living/silicon/robot
	var/shell = FALSE
	var/deployed = FALSE
	var/mob/living/silicon/ai/mainframe = null
	var/first_transfer = TRUE
	var/mob/living/carbon/human/protean_pilot = null
	var/protean_shell = FALSE
	var/shell_given_name = ""

/mob/living/silicon/robot/proc/ProteanShellName()
	return shell_given_name || "[modtype] Protean Shell [num2text(ident)]"

// Premade AI shell, for roundstart shells.
/mob/living/silicon/robot/ai_shell/Initialize(mapload)
	mmi = new /obj/item/mmi/inert/ai_remote(src)
	post_mmi_setup()
	return ..()

// Call after inserting or instantiating an MMI.
/mob/living/silicon/robot/proc/post_mmi_setup()
	if(istype(mmi, /obj/item/mmi/inert/ai_remote))
		make_shell()
		playsound(src, 'sound/machines/twobeep.ogg', 50, 0)
	else
		playsound(src, 'sound/voice/liveagain.ogg', 75, 1)
	return

/mob/living/silicon/robot/proc/make_shell()
	shell = TRUE
	braintype = "AI Shell"
	SetName("[modtype] AI Shell [num2text(ident)]")
	rbPDA = new /obj/item/pda/ai/shell(src)
	setup_PDA()
	GLOB.available_ai_shells |= src
	if(!QDELETED(camera))
		camera.c_tag = real_name	//update the camera name too
	notify_ai(ROBOT_NOTIFICATION_AI_SHELL)
	update_icon()

/mob/living/silicon/robot/proc/revert_shell()
	if(!shell)
		return
	undeploy()
	shell = FALSE
	GLOB.available_ai_shells -= src
	if(!QDELETED(camera))
		camera.c_tag = real_name
	update_icon()

// This should be called before the AI client/mind is actually moved.
/mob/living/silicon/robot/proc/deploy_init(mob/living/silicon/ai/AI)
	// Set the name when the AI steps inside.
	SetName("[AI.real_name] shell [num2text(ident)]")
	if(isnull(sprite_name)) // For custom sprites. It can only chance once in case there are two AIs with custom borg sprites.
		sprite_name = AI.real_name
	if(!QDELETED(camera))
		camera.c_tag = real_name

	// Have the borg have eyes when active.
	mainframe = AI
	deployed = TRUE
	update_icon()

	// Laws.
	connected_ai = mainframe // So they share laws.
	mainframe.connected_robots |= src
	lawsync()

	// Give button to leave.
	add_verb(src, /mob/living/silicon/robot/proc/undeploy_act)
	to_chat(AI, span_notice("You have connected to an AI Shell remotely, and are now in control of it.<br>\
	To return to your core, use the <b>Release Control</b> verb."))

	// Languages and comms.
	languages = AI.languages.Copy()
	speech_synthesizer_langs = AI.speech_synthesizer_langs.Copy()
	if(radio && AI.aiRadio) //AI keeps all channels, including Syndie if it is an Infiltrator.
//		if(AI.radio.syndie)
//			radio.make_syndie()
		radio.subspace_transmission = TRUE
		radio.channels = AI.aiRadio.channels

// Called after the AI transfers over.
/mob/living/silicon/robot/proc/post_deploy()
	return

/mob/living/silicon/robot/proc/undeploy(message)
	if(protean_pilot)
		ProteanReleaseShell(message)
		return

	if(!deployed || !mind || !mainframe)
		return
//	mainframe.redeploy_action.Grant(mainframe)
//	mainframe.redeploy_action.last_used_shell = src
	if(message)
		to_chat(src, span_notice(message))
	mind.transfer_to(mainframe)
	src.copy_vore_prefs_to_mob(mainframe)
	deployed = FALSE
	update_icon()
	mainframe.teleop = null
	mainframe.deployed_shell = null
	SetName("[modtype] AI Shell [num2text(ident)]")
//	undeployment_action.Remove(src)
	if(radio) //Return radio to normal
		radio.recalculateChannels()
	if(!QDELETED(camera))
		camera.c_tag = real_name	//update the camera name too
//	diag_hud_set_aishell()
//	mainframe.diag_hud_set_deployed()
	if(mainframe.laws)
		mainframe.laws.show_laws(mainframe) //Always remind the AI when switching
	mainframe = null

/mob/living/silicon/robot/proc/ProteanReleaseShell(message)
	var/mob/living/carbon/human/H = protean_pilot
	protean_pilot = null
	deployed = FALSE
	remove_verb(src, /mob/living/silicon/robot/proc/undeploy_act)
	SetName(ProteanShellName())
	update_icon()

	if(!H || QDELETED(H))
		ghostize()
		return

	if(message)
		to_chat(src, span_notice(message))

	src.copy_vore_prefs_to_mob(H)
	H.shell_form = null
	if(isbelly(loc))
		H.forceMove(loc)
	else
		H.forceMove(get_turf(src))

	H.vore_selected = vore_selected
	vore_selected = null
	H.mob_belly_transfer(src)
	soulgem?.transfer_self(H)
	handle_belly_update()
	H.handle_belly_update()

	if(ckey)
		H.ckey = ckey
	if(H.client)
		H.reset_perspective()

/mob/living/silicon/robot/proc/undeploy_act()
	set name = "Release Control"
	set desc = "Release control of a remote drone."
	set category = "Abilities.Silicon"

	undeploy("Remote session terminated.")

/mob/living/silicon/robot/attack_ai(mob/user)
	if(shell && CONFIG_GET(flag/allow_ai_shells) && (!connected_ai || connected_ai == user))
		var/mob/living/silicon/ai/AI = user
		if(istype(AI))		// Just in case we're clicked by a borg
			AI.deploy_to_shell(src)
	else
		return ..()

// Place this on your map to mark where a free AI shell will be.
// This can be turned off in the config (and is off by default).
// Note that mapping in more than one of these will result in multiple shells.
/obj/effect/landmark/free_ai_shell
	name = "free ai shell spawner"
	icon = 'icons/mob/screen1.dmi'
	icon_state = "x3"
	delete_me = TRUE

/obj/effect/landmark/free_ai_shell/Initialize(mapload)
	if(CONFIG_GET(flag/allow_ai_shells) && CONFIG_GET(flag/give_free_ai_shell))
		new /mob/living/silicon/robot/ai_shell(get_turf(src))
	return ..()

/mob/living/silicon/robot/protean_shell
	protean_shell = TRUE
	scrambledcodes = TRUE

/mob/living/silicon/robot/protean_shell/Initialize(mapload)
	. = ..()

	laws = new /datum/ai_laws()
	lawupdate = FALSE

	restrict_modules_to = GLOB.shell_module_types.Copy()
	SetName(ProteanShellName())
	GLOB.available_protean_shells |= src

/mob/living/silicon/robot/protean_shell/connect_to_ai(mob/living/silicon/ai/AI)
	return

/mob/living/silicon/robot/protean_shell/post_mmi_setup()
	playsound(src, 'sound/machines/twobeep.ogg', 50, 0)

/mob/living/silicon/robot/protean_shell/show_laws(everyone = 0)
	if(!laws || !LAZYLEN(laws.all_laws()))
		to_chat(src, span_notice("You are a protean piloting a shell. You have no laws."))
		return
	..()

/mob/living/silicon/robot/protean_shell/death(gibbed)
	if(protean_pilot)
		ProteanReleaseShell("Your shell has been destroyed.")
	return ..()

/mob/living/silicon/robot/protean_shell/Destroy()
	if(protean_pilot)
		ProteanReleaseShell()

	GLOB.available_protean_shells -= src
	return ..()
