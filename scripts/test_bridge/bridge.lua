-- Test set bridge. scripts/run_test_set.py copies this folder into the run's
-- mods folder next to the planner and writes case.lua (the draft's data file).
-- It runs Calculate plan and Create blueprint through the GUI actions, builds
-- the blueprint on a clear surface, measures the output and writes
-- script-output/tfp-test/result.json, which the runner reads.
local J=require('__tight-factory-planner__/scripts/generation')
local TICKS_PER_MINUTE=3600

local function describe(v) if type(v)=='string' then return v end return serpent.line(v,{nocode=true}) end

return {setup=function(UI)
local case_json=require('__tfp-project-tests__/case')
local case
local t={phase='start'}

local function click(action) UI.click{player_index=1,element={valid=true,type='button',tags={tfp=true,action=action}}} end
local function finish(result)
  result.name=case.name;result.warmup_ticks=t.warmup;result.window_ticks=t.window
  helpers.write_file('tfp-test/result.json',helpers.table_to_json(result),false)
  script.on_nth_tick(1,nil)
end

local function apply_stand_in(s,stand_in)
  s.targets=stand_in.targets;s.target=stand_in.targets[1].key;s.rate=stand_in.targets[1].rate
  s.decisions=s.decisions or {}
  for key,decision in pairs(stand_in.decisions or {}) do s.decisions[key]=decision end
end

local function start(e,p,s)
  if case.stand_in then apply_stand_in(s,case.stand_in) end
  click('preview')
  if not s.job then finish{status='failed',stage='calculate',error=describe(s.error or 'job did not start')};return end
  t.phase='plan';t.plan_start=e.tick
end

local function plan(e,p,s)
  local j=s.job
  -- Up to 400 job steps per game tick, no viewer pause between steps. The
  -- Calculate duration is the number of job steps (J.tick calls) it took.
  for i=1,400 do
    j.next_tick=0;local drawn=j.drawn;t.steps=(t.steps or 0)+1;J.tick(p,s,e.tick+i)
    if j.status=='done' or j.status=='failed' then break end
    if j.status=='retry' or j.drawn<drawn then return end
  end
  if j.status~='done' and j.status~='failed' then return end
  t.calc_ticks=t.steps
  if j.status=='failed' then finish{status='failed',stage='calculate',error=describe(j.error),calc_ticks=t.calc_ticks};return end
  -- A blueprint left in the cursor by the save would be exported in place of the new one.
  if p.cursor_stack and p.cursor_stack.valid_for_read then p.cursor_stack.clear() end
  click('blueprint')
  local stack=p.cursor_stack
  if not (stack and stack.is_blueprint_setup()) then finish{status='failed',stage='blueprint',error=describe(s.error or 'no blueprint'),calc_ticks=t.calc_ticks};return end
  local exported=#(stack.get_blueprint_entities() or {})
  if math.abs(exported-#s.plan.entities)>0.01*#s.plan.entities then finish{status='failed',stage='blueprint',error='blueprint has '..exported..' entities, plan has '..#s.plan.entities,calc_ticks=t.calc_ticks};return end
  t.blueprint=stack.export_stack()
  helpers.write_file('tfp-test/blueprint.txt',t.blueprint,false)
  local pl=s.plan
  local targets=s.targets
  if not targets or #targets==0 then targets={{key=s.target,rate=s.rate}} end
  local fb=pl.city_blocks and pl.city_blocks.factory_bounds
  t.info={calc_ticks=t.calc_ticks,width=fb and fb.x1-fb.x0 or pl.bounds.width,height=fb and fb.y1-fb.y0 or pl.bounds.height,
    city_blocks=pl.city_blocks and pl.city_blocks.units,entities=#pl.entities,sections=pl.sections,
    strategy=pl.layout_strategy,targets=targets,attempt=j.attempt}
  t.phase='build'
end

local function power(surface,force)
  -- One energy source per electric network so every section has power.
  local done={};local count=0
  for _,pole in pairs(surface.find_entities_filtered{type='electric-pole'}) do
    local id=pole.electric_network_id
    if id and not done[id] then
      local pos=surface.find_non_colliding_position('electric-energy-interface',pole.position,4,1)
      if pos then
        local src=surface.create_entity{name='electric-energy-interface',position=pos,force=force}
        if src then
          if src.electric_network_id==id then
            src.electric_buffer_size=1e10;src.power_production=1e8;src.energy=1e10;done[id]=true;count=count+1
          else src.destroy() end
        end
      end
    end
  end
  return count
end

local function build(e,p)
  local force=p.force
  local surface=game.create_surface('tfp-test',{default_enable_all_autoplace_controls=false,
    autoplace_settings={entity={treat_missing_as_default=false},tile={treat_missing_as_default=false},decorative={treat_missing_as_default=false}}})
  surface.generate_with_lab_tiles=true
  local inventory=game.create_inventory(1);local bp=inventory[1]
  if bp.import_stack(t.blueprint)~=0 then finish{status='failed',stage='build',error='blueprint import failed'};return end
  local planned=bp.get_blueprint_entities() or {}
  local minx,miny,maxx,maxy=0,0,0,0
  for _,ent in ipairs(planned) do minx=math.min(minx,ent.position.x);miny=math.min(miny,ent.position.y);maxx=math.max(maxx,ent.position.x);maxy=math.max(maxy,ent.position.y) end
  -- The game centres the blueprint on the build position, so cover the full width and height on every side.
  local width,height=maxx-minx,maxy-miny
  for x=-width-64,width+128,128 do for y=-height-64,height+128,128 do surface.request_to_generate_chunks({x,y},3) end end
  surface.force_generate_chunk_requests()
  local ghosts=bp.build_blueprint{surface=surface,force=force,position={0,0},force_build=true,skip_fog_of_war=true}
  local ports={};local built=0;local made,failed=0,nil
  for _,ghost in pairs(ghosts) do
    made=made+1
    if ghost.valid and ghost.name=='entity-ghost' then
      local meta=(ghost.tags or {}).tfp_port
      local items,entity=ghost.revive{raise_revive=false}
      if not entity and not failed then failed=ghost.valid and (ghost.ghost_name..' at '..serpent.line(ghost.position)..' chunk '..tostring(surface.is_chunk_generated({math.floor(ghost.position.x/32),math.floor(ghost.position.y/32)}))) or 'ghost invalid after revive' end
      if entity then
        built=built+1
        if meta then ports[#ports+1]={e=entity,kind=meta.kind,key=meta.key:match(':(.+)'),fluid=meta.key:match('^fluid')~=nil} end
      end
    end
  end
  inventory.destroy()
  t.info.planned=#planned;t.info.built=built;t.info.ghosts=made;t.info.first_failure=failed;t.info.ports=#ports
  if built~=#planned then finish{status='failed',stage='build',error='built '..built..' of '..#planned..' entities',info=t.info};return end
  t.ports=ports
  t.info.power_networks=power(surface,force)
  if t.info.power_networks==0 then finish{status='failed',stage='build',error='no powered network',info=t.info};return end
  t.run_start=e.tick;t.out={};t.series={};t.phase='run'
end

local function run(e)
  for _,port in ipairs(t.ports) do
    local entity=port.e
    if entity.valid then
      if port.fluid then
        if port.kind=='in' then entity.insert_fluid{name=port.key,amount=1000} else entity.remove_fluid(1,1000) end
      else
        for lane=1,2 do
          local line=entity.get_transport_line(lane)
          if port.kind=='in' then line.insert_at_back{name=port.key,count=1}
          else
            for _,item in pairs(line.get_contents()) do
              local n=line.remove_item{name=item.name,count=item.count}
              t.out[item.name]=(t.out[item.name] or 0)+n
            end
          end
        end
      end
    end
  end
  local dt=e.tick-t.run_start
  if dt>0 and dt%(5*TICKS_PER_MINUTE)==0 then
    local copy={};for k,v in pairs(t.out) do copy[k]=v end
    t.series[#t.series+1]={tick=dt,out=copy}
  end
  if dt==t.warmup then t.out={} end
  if dt>=t.warmup+t.window then
    local info=t.info;info.status='ok';info.out=t.out;info.series=t.series
    finish(info)
  end
end

script.on_nth_tick(1,function(e)
  if not case then
    local data=helpers.json_to_table(case_json)
    if not data then script.on_nth_tick(1,nil);log('TEST SET case unreadable');return end
    case=data;t.warmup=math.floor((case.warmup_minutes or 30)*TICKS_PER_MINUTE);t.window=math.floor((case.window_minutes or 30)*TICKS_PER_MINUTE)
  end
  local ok,err=pcall(function()
    local p=game.players[1]
    if p and remote.interfaces['old-planner-settings'] and not (storage.tfp and storage.tfp[1]) then
      storage.tfp=storage.tfp or {};storage.tfp[1]=remote.call('old-planner-settings','settings')
    end
    local s=storage.tfp and storage.tfp[1]
    if not (p and s) then finish{status='failed',stage='start',error='save has no planner settings for player 1'};return end
    if t.phase=='start' then start(e,p,s)
    elseif t.phase=='plan' then plan(e,p,s)
    elseif t.phase=='build' then build(e,p)
    elseif t.phase=='run' then run(e) end
  end)
  if not ok then finish{status='failed',stage=t.phase,error=describe(err)} end
end)
end}
