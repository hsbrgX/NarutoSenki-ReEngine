-- Template for a custom character AI; copy to CustomAI/<Name>.lua and edit.
-- A custom AI file must return exactly one function like this one.
return function(unit, H)

    local target = unit:findEnemy2("Hero")
    if target and H.canAct(unit) then
        local sp = H.spOf(unit, target)

        if unit.enemyCombatPoint - unit.friendCombatPoint > 3000
            and not unit._isHealling and not unit._isControled then
            if math.abs(sp.x) < 160 then unit:stepBack2() else unit:idle() end
            return
        end

        if math.abs(sp.x) < 96 then
            H.chain(unit, target, sp, {
                H.O2(), H.S2(), H.S1(), H.N,
            })
            return
        end

        H.walkTo(unit, sp)
        return
    end

    local target2 = unit:findEnemy2("Flog") or unit:findEnemy2("Tower")
    if target2 then
        local sp = H.spOf(unit, target2)
        if math.abs(sp.x) > 32 or math.abs(sp.y) > 32 then
            H.walkTo(unit, sp)
            return
        end
        unit:changeSide(sp)
        unit:attack(H.AB.NAttack)
        return
    end

    unit:stepOn()
end
