
local club=game.ReplicatedStorage.DalbitClub
local original=club.RaveRigVenue
local source=original.Source
local needle="\t\tsession.prepare(key, nil, comfort)"
local count=0
local instrumented=source:gsub(needle:gsub("([^%w])","%%%1"),function()
 count+=1
 return "\t\tlocal before = os.clock()\n\t\tPROBE.current = key\n\t\ttable.insert(PROBE.events, {kind='prepareStart', key=key, t=before-PROBE.t0})\n\t\tsession.prepare(key, nil, comfort)\n\t\ttable.insert(PROBE.events, {kind='prepareEnd', key=key, t=os.clock()-PROBE.t0, duration=os.clock()-before})"
end)
assert(count==1,"prepare marker mismatch")
local beginNeedle="\tlocal keys: { string } = {}"
assert(instrumented:find(beginNeedle,1,true),"start marker missing")
instrumented=instrumented:gsub(beginNeedle:gsub("([^%w])","%%%1"), "\tPROBE.t0 = os.clock()\n\tPROBE.status = 'warming'\n"..beginNeedle,1)
local endNeedle="\t\ttask.wait()\n\tend\nend\n\nfunction RaveRigVenue.start"
assert(instrumented:find(endNeedle,1,true),"end marker missing")
instrumented=instrumented:gsub(endNeedle:gsub("([^%w])","%%%1"),"\t\ttask.wait()\n\tend\n\tPROBE.status = 'done'\n\tPROBE.total = os.clock()-PROBE.t0\nend\n\nfunction RaveRigVenue.start",1)
instrumented="local PROBE = {events={}, status='created',t0=os.clock()}\n"..instrumented
instrumented=instrumented:gsub("return table.freeze%(RaveRigVenue%)","RaveRigVenue.measurement = PROBE\nreturn table.freeze(RaveRigVenue)",1)
local clone=original:Clone();clone.Name="SeoulCompileMeasurement";clone.Source=instrumented;clone.Parent=club
local state={clone=clone,status="starting",parity={}}
_G.SeoulCompileMeasurement=state
for _,name in {'RaveRigVenue','VenueShow','VenueTrack','VenueRigSession','SeoulManifest','SeoulRoom'}do
 local s=club[name].Source;local sum=0;for i=1,#s do sum=(sum*31+string.byte(s,i))%1000000007 end;state.parity[name]={length=#s,checksum=sum}
end
task.spawn(function()
 local ok,err=pcall(function()
  local api=require(clone);state.api=api
  local Kit=require(game.ReplicatedStorage.DalbitShared.Kit)
  local venue=Kit.ShowVenues.hanmadang
  local beams=require(club.VenueBeams).of(venue,require(club.ClubWarn).new('SeoulCompileMeasurement',warn))
  local before=os.clock()
  state.handle=api.start({venueId='hanmadang',venue=venue,bus=require(club.RaveBuses).of('hanmadang'),module=club,plan=require(game.ReplicatedStorage.DalbitShared.SeoulShowPlan),beams=beams,warn=warn})
  assert(state.handle,'nil handle')
  state.startDuration=os.clock()-before
  state.handle.comfort.flashMaxRate=venue.Show.Flash.MaxRate
  state.handle.comfort.reduceMotion=game.Players.LocalPlayer:GetAttribute(Kit.House.ReduceMotion)==true
  state.status='started'
 end)
 if not ok then state.status='error';state.error=tostring(err)end
end)
return {installed=true,name=clone.Name,prepareReplacements=count}

