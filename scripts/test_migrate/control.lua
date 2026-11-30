-- Test side only. The test set saves were made while the planner was called
-- auto-factory-planner, so their settings sit in that mod's storage. Loading
-- this stub under the old name keeps that storage alive and hands the first
-- player's settings to the test bridge, which copies them into the renamed mod.
remote.add_interface('old-planner-settings',{
  settings=function() return storage.afp and storage.afp[1] end,
})
