class_name PowerGridSim
extends RefCounted

const LABELS := ["总闸","前灯","后灯","板灯","备用 04","插座","多媒体","备用 07"]
const WALL := [1,2,3,6]
const RATINGS := [32.0,10.0,10.0,10.0,10.0,16.0,16.0,16.0]
const RESET_COOLDOWN_DURATION := 4.5
const PF := 0.95
const ADAPTER_EFFICIENCY := 0.90
const RELAY_DELAY := 30.0
var breaker_cap_amps := 32.0
var current_amps := 0.0
var load_ratio := 0.0
var strip_connected := true
var tripped := false
var breaks := {}
var trip_index := -1
var branch_fault_chance := 0.0
var branch_fault_left := 0.0
var reset_cooldown := 0.0
var warning := false
var power_supplied := true
var levers := [true,true,true,true,false,true,true,false]
var switches := [true,true,true,true]
var source_v := 220.0
var bus_v := 220.0
var voltage_dwell := 0.0
var voltage_fault := ""
var trip_reason := ""
var fault_chance := 0.0
var rng := RandomNumberGenerator.new()
var sample_clock := 0.0
var surge_left := 0.0
var offset_v := 0.0
var incoming_v: float:
	get:return maxf(0,source_v+offset_v)
var relay_open := false
var recovery := 0.0
var strip_level := 0
var strip_lock := 0.0
var heat := PackedFloat64Array()
var amps := PackedFloat64Array()
var watts := PackedFloat64Array()
var extra_w := PackedFloat64Array()

func configure(cfg: Dictionary, upgrades: Dictionary):
	source_v=float(cfg.get("source_v",220))
	fault_chance=clampf(float(cfg.get("voltage_event_chance",0)),0,1)
	rng.seed=int(cfg.get("line_seed",42))
	branch_fault_chance=clampf(float(cfg.get("branch_fault_chance",0)),0,1)
	branch_fault_left=0.0
	breaks.clear()
	breaker_cap_amps=float(cfg.get("breaker_cap_amps",32))
	strip_level=clampi(int(upgrades.get("surge_strip",0)),0,3)
	strip_connected=true
	tripped=false
	trip_index=-1
	trip_reason=""
	relay_open=false
	recovery=0
	strip_lock=0
	reset_cooldown=0
	surge_left=0
	sample_clock=0
	offset_v=0
	voltage_dwell=0
	voltage_fault=""
	levers=[true,true,true,true,false,true,true,false]
	switches=[true,true,true,true]
	for values in [watts,amps,heat,extra_w]:
		values.resize(8)
		values.fill(0)
	measure(0)
	_refresh_power_supplied()

func lever_up(i:int)->bool:
	return levers[i] and not breaks.has(i)

func live(i:int)->bool:
	return lever_up(0) and lever_up(i) and not relay_open and incoming_v>0

func output(i:int)->bool:
	return live(i) and (switches[WALL.find(i)] if i in WALL else true)

func toggle_lights():
	var on=not (switches[0] or switches[1] or switches[2])
	for i in 3:switches[i]=on

func set_lever(i:int,up:bool)->bool:
	if i<0 or i>=8:return false
	if breaks.has(i):return try_reset_breaker(i) if up else false
	levers[i]=up
	if not lever_up(0):
		current_amps=0
		bus_v=0
		load_ratio=0
		amps.fill(0)
		watts.fill(0)
	_refresh_power_supplied()
	return true

func toggle_strip()->bool:
	strip_connected=not strip_connected
	_refresh_power_supplied()
	return strip_connected

func unplug_by_teacher():
	strip_connected=false
	_refresh_power_supplied()

func try_reset_breaker(i:int=-1)->bool:
	if i<0:i=trip_index
	if not breaks.has(i) or breaks[i]>0 or relay_open:return false
	heat[i]=0
	breaks.erase(i)
	refresh_trip()
	_refresh_power_supplied()
	return true

func refresh_trip():
	tripped=not breaks.is_empty()
	trip_index=breaks.keys()[0] if tripped else -1
	reset_cooldown=breaks.get(trip_index,0.0)
	trip_reason=LABELS[trip_index]+"过流" if tripped else ""

func _refresh_power_supplied():
	power_supplied=strip_connected and live(5) and strip_lock<=0

func update_line(dt:float):
	surge_left=maxf(0,surge_left-dt)
	if surge_left<=0:offset_v=0
	branch_fault_left=maxf(0,branch_fault_left-dt)
	sample_clock+=dt
	while sample_clock>=1:
		sample_clock-=1
		if power_supplied and rng.randf()<branch_fault_chance:branch_fault_left=.08
		if surge_left<=0 and rng.randf()<fault_chance:
			offset_v=rng.randf_range(-62,-22) if rng.randf()<.7 else rng.randf_range(18,58)
			surge_left=rng.randf_range(.12,1.05)
	var v=incoming_v
	voltage_fault="欠压" if v<198 else ("过压" if v>235.4 else "")
	if relay_open:
		recovery=maxf(0,recovery-dt) if v>=190 and v<=255 else RELAY_DELAY
		if recovery<=0:relay_open=false
	else:
		voltage_dwell=voltage_dwell+dt if v<=170 or v>=270 else 0.0
		if voltage_dwell>=.2:
			relay_open=true
			recovery=RELAY_DELAY
			voltage_dwell=0
	strip_lock=maxf(0,strip_lock-dt)
	if strip_level>0 and (v<185 or v>255):strip_lock=4.0-strip_level
	_refresh_power_supplied()

func measure(device_w:float):
	watts.fill(0)
	watts[1]=144
	watts[2]=72
	watts[3]=72
	watts[5]=device_w/ADAPTER_EFFICIENCY if power_supplied else 0
	watts[6]=120
	for i in range(1,8):
		watts[i]=maxf(0,watts[i]+extra_w[i]) if output(i) else 0.0
		watts[0]+=watts[i]
	bus_v=incoming_v if live(0) else 0.0
	for i in 8:amps[i]=watts[i]/(bus_v*PF) if bus_v>1 else 0.0
	# Fault current is a transient, not delivered appliance energy.
	if branch_fault_left>0 and power_supplied:
		amps[5]+=8*RATINGS[5]
		amps[0]+=8*RATINGS[5]
	current_amps=amps[0]
	load_ratio=current_amps/maxf(.1,breaker_cap_amps)

# Approximate time-current envelope. Integration uses simulation seconds.
func trip_seconds(ratio:float)->float:
	if ratio<=1.13:return INF
	if ratio>=7.5:return .025
	if ratio>=2.55:return 12.0*pow(2.55/ratio,3)
	if ratio>=1.45:return 1800.0*pow(12.0/1800.0,(ratio-1.45)/1.1)
	return 1800.0*.32/(ratio-1.13)

func step(dt:float,active:bool,charging:bool,phone_charging:bool,_thermal:float)->Dictionary:
	return advance(dt,(26.5 if active else 6.8)+(18.0 if charging else 0.0)+(12.0 if phone_charging else 0.0))

func step_metered(dt:float,snapshots:Dictionary)->Dictionary:
	var w=0.0
	for d in snapshots.values():w+=maxf(0,float(d.get("external_supply_w",0)))
	return advance(dt,w)

func advance(dt:float,device_w:float)->Dictionary:
	for i in breaks:breaks[i]=maxf(0,breaks[i]-dt)
	var was_open=relay_open
	update_line(dt)
	measure(device_w)
	var just=false
	warning=voltage_fault!="" or relay_open
	for i in [1,2,3,4,5,6,7,0]:
		var ratio=amps[i]/maxf(.1,breaker_cap_amps if i==0 else RATINGS[i])
		if ratio>=.85:warning=true
		var duration=trip_seconds(ratio)
		heat[i]=maxf(0,heat[i]-dt/240.0) if is_inf(duration) else heat[i]+dt/duration
		if not breaks.has(i) and heat[i]>=1.0 and ratio>1.13:
			breaks[i]=RESET_COOLDOWN_DURATION
			if i==5:branch_fault_left=0.0
			just=true
			_refresh_power_supplied()
			measure(device_w)
	refresh_trip()
	return {"just_tripped":just,"relay_cut":not was_open and relay_open,"power_supplied":power_supplied,
		"warning":warning,"load_ratio":load_ratio,"current_amps":current_amps,"bus_v":bus_v}
