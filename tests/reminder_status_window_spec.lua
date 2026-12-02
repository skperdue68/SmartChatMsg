local f=dofile('tests/eso_fixture.lua');local s,eq=f.scm,f.eq
local function reminder(rows)
    f.reset();f.entry('a','ad','Amber Traders','Standalone reminder text','Guild')
    assert(s:SaveGuildSchedule('ad','Amber Traders',{mode='REMINDER',timelineVersion=1,enabled=true,startDate='2026-10-08',startTime='08:00 PM',recurrence='DAILY',importantTimes={},reminders=rows}))
    return assert(s:GetGuildSchedule('ad','Amber Traders'))
end
local evening={id='evening',label='Evening',start={kind='DAY',days=0,time='08:00 PM'},finish={kind='DAY',days=0,time='09:00 PM'},intervalMinutes=30,messageIds={'a'}}
local night={id='night',label='Night',start={kind='DAY',days=0,time='10:00 PM'},finish={kind='DAY',days=0,time='11:00 PM'},intervalMinutes=60,messageIds={'a'}}

-- Inside an open window the card states that window and when it closes.
local c=reminder({evening,night})
now=s:ParseEasternDateTime('2026-10-08','08:30 PM')
local row=assert(s:GetRepeatStatusPanelRows()[1])
eq(row.promotionText,nil,'a reminder has no event promotion to name')
assert(row.displayName:find('Window closes in 30:00',1,true),row.displayName)
assert(not row.displayName:find('Starts in',1,true),row.displayName)
eq(row.windowText,s:FormatScheduleDateTime(c.eventAtUtc,c)..' → '..s:FormatScheduleDateTime(c.eventAtUtc+3600,c))
assert(row.statusText:find('Period: Evening',1,true),row.statusText)

-- Between two windows the card names the next announcement window instead of
-- claiming the occurrence is complete.
now=s:ParseEasternDateTime('2026-10-08','09:30 PM')
row=assert(s:GetRepeatStatusPanelRows()[1],'the card must stay visible between windows')
assert(row.displayName:find('(Scheduled) Next window in 30:00',1,true),row.displayName)
eq(row.promotionText,nil)
local nightStart=s:ParseEasternDateTime('2026-10-08','10:00 PM')
eq(row.windowText,s:FormatScheduleDateTime(nightStart,c)..' → '..s:FormatScheduleDateTime(nightStart+3600,c))
assert(not row.statusText:find('Complete for this occurrence',1,true),row.statusText)
assert(row.statusText:find('Waiting for the next window',1,true),row.statusText)
local statusText,nextSendText,nextSendAt=s:GetScheduledCardDetails('ad','Amber Traders','ON')
assert(statusText:find('Waiting for the next window',1,true),statusText)
eq(nextSendText,'Next window in 30:00');eq(nextSendAt,nightStart)

-- Inside the later window the card follows the active period again.
now=nightStart+60
row=assert(s:GetRepeatStatusPanelRows()[1])
assert(row.displayName:find('Window closes in 59:00',1,true),row.displayName)
eq(row.windowText,s:FormatScheduleDateTime(nightStart,c)..' → '..s:FormatScheduleDateTime(nightStart+3600,c))

-- A real event keeps its start countdown and promotion line.
f.reset();f.entry('a','ad','Amber Traders','PvP today','Guild')
assert(s:SaveGuildSchedule('ad','Amber Traders',{mode='EVENT',enabled=true,eventDate='2026-10-08',eventTime='09:00 PM',promotionDays=0,endDelayMinutes=60,intervalMinutes=5}))
now=s:ParseEasternDateTime('2026-10-08','08:00 PM')
row=assert(s:GetRepeatStatusPanelRows()[1])
assert(row.displayName:find('Starts in 1:00:00',1,true),row.displayName)
assert(row.promotionText,'an event still shows its promotion window');eq(row.windowText,nil)
print('reminder cards state the announcement window instead of an event countdown')
