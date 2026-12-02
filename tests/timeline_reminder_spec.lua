local f=dofile('tests/eso_fixture.lua');local s,eq=f.scm,f.eq
f.reset();f.entry('a','ad','Amber Traders','Standalone reminder text','Guild')
local d={mode='REMINDER',enabled=true,timelineVersion=1,startDate='2026-10-27',startTime='06:00 PM',recurrence='DAILY',intervalMinutes=30,importantTimes={},reminders={
 {id='evening',label='Evening',start={kind='DAY',days=0,time='06:00 PM'},finish={kind='DAY',days=0,time='09:00 PM'},intervalMinutes=30,messageIds={'a'}},
 {id='notice',label='Notice',start={kind='OFFSET',minutes=120},once=true,timeSensitive=true,lateMinutes=5,messageIds={'a'}}}}
assert(s:SaveGuildSchedule('ad','Amber Traders',d))
local c=assert(s:GetGuildSchedule('ad','Amber Traders'))
eq(c.mode,'REMINDER','reminder mode must survive normalization')
eq(c.timelineVersion,1)
eq(c.eventDurationMinutes,nil,'a standalone reminder has no event duration')
eq(s:GetScheduleOccurrenceDate(c,c.eventAtUtc),'2026-10-27','the reminder date anchors the first occurrence')
local occ=s:GetScheduleOccurrence(c,c.eventAtUtc)
eq(occ.startsAtUtc,c.eventAtUtc)
eq(occ.endsAtUtc,c.eventAtUtc+3*3600,'a three-hour window must not be capped at the old two-minute reminder default')
now=c.eventAtUtc
eq(s:GetGuildScheduleState('ad','Amber Traders'),'RUNNING')
local row=s:GetActiveTimelineReminder(c,now);eq(row.id,'evening')
eq(s:GetScheduleIntervalMinutes('ad','Amber Traders'),30)
eq(s:GetScheduledMessageEntries('ad','Amber Traders')[1].id,'a')
eq(s:GetScheduledDueAt('ad','Amber Traders','evening'),now)
-- The window keeps running past two hours, and the milestone wins inside it.
now=c.eventAtUtc+2*3600;eq(s:GetActiveTimelineReminder(c,now).id,'notice')
now=c.eventAtUtc+3*3600+1;eq(s:GetActiveTimelineReminder(c,now),nil)
local nextOcc=s:GetUpcomingScheduleOccurrences(c,c.eventAtUtc+3*3600+1,1)[1]
eq(s:GetScheduleOccurrenceDate(c,nextOcc.eventAtUtc),'2026-10-28','daily recurrence follows the reminder date')
-- SavedVariables keeps a reminder timeline instead of discarding it.
ZO_SavedVars={NewAccountWide=function()return s.savedVars end};s:InitializeSavedVars()
c=assert(s:GetGuildSchedule('ad','Amber Traders'));eq(c.mode,'REMINDER');eq(#c.reminders,2)
-- Portable export and merge import preserve the standalone reminder.
local exported=f.currentExport()
assert(exported:find('SCHEDULEOPTIONS_V1',1,true))
local clock=c.eventAtUtc
f.reset();now=clock
assert(s:ImportSettingsFromString(exported))
c=assert(s:GetGuildSchedule('ad','Amber Traders'))
eq(c.mode,'REMINDER');eq(c.timelineVersion,1);eq(c.reminders[1].label,'Evening')
now=c.eventAtUtc;eq(s:GetGuildScheduleState('ad','Amber Traders'),'RUNNING')
-- The native settings editor exposes the reminder clock and no event controls.
s.savedVars.selectedMessagesCommand='ad';s.GetSelectedGuildNameForMessages=function() return 'Amber Traders' end;s.RefreshSettingsUI=function() end;s.scheduleEditor=nil
local controls=s:BuildScheduleOptionControls()
local function find(list,name) for _,control in ipairs(list or {}) do if control.name==name or control.reference==name then return control end;if control.controls then local hit=find(control.controls,name);if hit then return hit end end end end
local timing=assert(find(controls,'SCM_ReminderTimingSubmenu'),'reminder timing controls must be editable')
eq(find(controls,'SCM_EventTimingSubmenu'),nil,'event timing must not be offered for a reminder')
eq(find(controls,'SCM_PeriodDurationSlider'),nil,'event duration must not be offered for a reminder')
local editor=s:GetScheduleEditorDraft()
eq(editor.mode,'REMINDER')
timing.controls[1].setFunc(s:ScheduleDateToPicker('2026-10-28'))
eq(editor.startDate,'2026-10-28')
assert(s:SaveGuildSchedule('ad','Amber Traders',editor))
c=assert(s:GetGuildSchedule('ad','Amber Traders'))
eq(s:GetScheduleOccurrenceDate(c,c.eventAtUtc),'2026-10-28')
-- The event planner refuses rather than rewriting the reminder as an event.
s.scheduleEditor=nil
local model=s:CreatePlannerDraft('ad','Amber Traders')
local validated,reason=s:ValidatePlannerDraft(model)
eq(validated,nil);assert(type(reason)=='string' and reason:find('standalone reminder',1,true))
-- An eligible window prepares chat through the normal scheduled path.
now=c.eventAtUtc
assert(s:RequestScheduledDelivery('ad','Amber Traders',true))
s:ProcessChatPopulationQueue()
assert(s.pendingRestoreState,'standalone reminder must prepare chat when due')
eq(s.pendingRestoreState.metadata.selectedEntryId,'a')
-- The web editor's generated file (SmartChatMsg-Web feat/standalone-reminders)
-- must load unchanged: WEEKLY weekdays 1=Sunday..7=Saturday, a DAY finish that
-- crosses midnight, and an availability table used only for the daily maximum.
f.reset();f.entry('a','ad','Amber Traders','Standalone reminder text','Guild')
local web={timelineVersion=1,mode='REMINDER',timeZone='ET',startDate='2026-12-02',startTime='10:00 PM',recurrence='WEEKLY',specialPattern='NONE',weekdays={[6]=true},enabled=true,paused=false,importantTimes={},messageVariants={},reminders={
 {id='night',label='Night',start={kind='DAY',days=0,time='10:00 PM'},finish={kind='DAY',days=1,time='02:00 AM'},once=false,timeSensitive=false,lateMinutes=5,intervalMinutes=120,enabled=true,paused=false,messageIds={[1]='a'},availability={enabled=false,startMinute=0,endMinute=1440,maxPerDay=4}}}}
local webSchedule,webReason=s:NormalizeSchedule(web)
assert(webSchedule,'web reminder must load: '..tostring(webReason))
eq(webSchedule.mode,'REMINDER');eq(webSchedule.eventDurationMinutes,nil)
eq(webSchedule.reminders[1].availability.maxPerDay,4,'the web daily maximum must be kept')
local webOcc=s:GetScheduleOccurrence(webSchedule,webSchedule.eventAtUtc)
eq(webOcc.endsAtUtc-webOcc.startsAtUtc,4*3600,'a web reminder that crosses midnight keeps its hours')
eq(s:GetScheduleOccurrenceDate(webSchedule,webOcc.eventAtUtc),'2026-12-04','weekday 6 is the Friday window')
webSchedule.availabilityUsage={}
for _=1,4 do s:RecordReminderAvailabilityUsage(webSchedule,webSchedule.reminders[1],webOcc.eventAtUtc) end
assert(s:GetReminderDailyLimit(webSchedule,webSchedule.reminders[1],webOcc.eventAtUtc).reached,'the web daily maximum must cap the window')
assert(s:SaveGuildSchedule('ad','Amber Traders',web))
eq(s:GetGuildSchedule('ad','Amber Traders').reminders[1].id,'night','a web reminder must save like any other')
-- Legacy window schedules remain unsupported by the timeline layer.
assert(not s:NormalizeSchedule({mode='WINDOW',timelineVersion=1,enabled=true,startDate='2026-10-27',startTime='06:00 PM',endDate='2026-10-27',endTime='07:00 PM',recurrence='NONE',intervalMinutes=5,reminders={{id='r',start={kind='OFFSET',minutes=0},finish={kind='OFFSET',minutes=30},intervalMinutes=5,messageIds={'a'}}}}))
print('standalone reminder timelines normalize, persist, transfer, edit and deliver without an event')
