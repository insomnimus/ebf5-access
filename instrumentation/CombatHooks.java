import com.jpexs.decompiler.flash.abc.*;
import com.jpexs.decompiler.flash.abc.types.MethodBody;
import com.jpexs.decompiler.flash.abc.avm2.instructions.AVM2Instruction;
import com.jpexs.helpers.MemoryInputStream;
import java.io.*;
import java.nio.file.*;
import java.util.*;

public class CombatHooks {
    private static AVM2Instruction op(int opcode, int... operands) {
        return new AVM2Instruction(0, opcode, operands);
    }

    private static void hook(ABC abc, String owner, String method, int count, String event) {
        MethodBody body = abc.findBodyByClassAndName(owner, method);
        if (body == null || abc.method_info.get(body.method_info).param_types.length != count)
            throw new IllegalStateException("Unexpected method " + owner + "." + method);
        boolean afterOnly = event.equals("reinforcement");
        if (!afterOnly) inject(abc, body, 0, count, event);
        if (afterOnly || event.equals("wave") || event.equals("hit") || event.equals("heal") || event.equals("gameOver")) {
            List<AVM2Instruction> code = body.getCode().code;
            int returns = 0;
            for (int i = code.size() - 1; i >= 0; --i) {
                if (code.get(i).definition.instructionName.startsWith("return")) {
                    // makeFoe replaces the requested slot and refreshes the HUD before returning.
                    if (afterOnly) inject(abc, body, i, 1, event);
                    else inject(abc, body, i, 0, event + "Resolved");
                    returns++;
                }
            }
            if (returns == 0) throw new IllegalStateException("Missing return in " + method);
        }
        body.max_stack += count + 3;
        body.setModified();
    }

    private static void inject(ABC abc, MethodBody body, int index, int count, String event) {
        List<AVM2Instruction> code = new ArrayList<>();
        code.add(op(0x60, abc.constants.getPublicQnameId("AccessBridge", true))); // getlex
        code.add(op(0x2c, abc.constants.getStringId(event, true))); // pushstring
        for (int i = 0; i <= count; i++) code.add(op(0x62, i)); // receiver, arguments
        code.add(op(0x4f, abc.constants.getPublicQnameId("emit", true), count + 2));
        body.insertAll(index, code);
    }

    // Only the successful path calls castSpell. At this point autoSpell local 2
    // still holds the exact equip, even when two items grant the same skill.
    private static void hookGearCast(ABC abc, String method) {
        MethodBody body = abc.findBodyByClassAndName("Player", method);
        if (body == null) throw new IllegalStateException("Missing Player." + method);
        List<AVM2Instruction> code = body.getCode().code;
        int site = -1;
        for (int i = 0; i < code.size(); i++) {
            AVM2Instruction ins = code.get(i);
            if (!ins.definition.instructionName.equals("callpropvoid")) continue;
            int name = abc.constants.getMultiname(ins.operands[0]).name_index;
            if (!"castSpell".equals(abc.constants.getString(name))) continue;
            if (site != -1 || ins.operands[1] != 0)
                throw new IllegalStateException("Unexpected cast in Player." + method);
            site = i;
        }
        if (site == -1) throw new IllegalStateException("Missing cast in Player." + method);
        // bonusSpell always uses the player's weapon.
        boolean auto = method.equals("autoSpell");
        body.insertAll(site, Arrays.asList(
            op(0x60, abc.constants.getPublicQnameId("AccessBridge", true)),
            op(0x2c, abc.constants.getStringId("gearCast", true)), op(0x62, 0),
            auto ? op(0x62, 2) : op(0x20), // getlocal 2 or pushnull
            op(0x4f, abc.constants.getPublicQnameId("emit", true), 3)));
        body.max_stack += 4;
        body.setModified();
    }

    private static void hookMedalUnlock(ABC abc) {
        MethodBody body = abc.findBodyByClassAndName("Medals", "unlock");
        if (body == null || abc.method_info.get(body.method_info).param_types.length != 1)
            throw new IllegalStateException("Unexpected Medals.unlock signature");
        // Only the successful path writes medal.unlocked = true.
        List<AVM2Instruction> code = body.getCode().code;
        int site = -1;
        for (int i = 1; i < code.size(); i++) {
            AVM2Instruction ins = code.get(i);
            if (!ins.definition.instructionName.equals("setproperty")) continue;
            int name = abc.constants.getMultiname(ins.operands[0]).name_index;
            if (!"unlocked".equals(abc.constants.getString(name))) continue;
            if (site != -1 || !code.get(i - 1).definition.instructionName.equals("pushtrue"))
                throw new IllegalStateException("Unexpected write to medal.unlocked");
            site = i + 1;
        }
        if (site == -1) throw new IllegalStateException("Missing medal unlock");
        inject(abc, body, site, 1, "medalUnlocked");
        body.max_stack += 4;
        body.setModified();
    }

    // Inventory has no common add method. Observe only gameplay grants, never
    // initialization, save restoration or temporary forge preview writes.
    private static void hookGrants(ABC abc, String owner, String method, String source,
                                   int quantities, int ownership) {
        MethodBody body = abc.findBodyByClassAndName(owner, method);
        if (body == null) throw new IllegalStateException("Missing " + owner + "." + method);
        List<AVM2Instruction> code = body.getCode().code;
        int value = body.max_regs++, before = body.max_regs++;
        for (int i = code.size() - 1; i >= 0; --i) {
            AVM2Instruction write = code.get(i);
            if (!write.definition.instructionName.equals("setproperty")) continue;
            int property = write.operands[0];
            String field = abc.constants.getString(abc.constants.getMultiname(property).name_index);
            if ("quantity".equals(field)) quantities--;
            else if ("owned".equals(field)) ownership--;
            else continue;

            // End the sequence at the original write. Branches which skip an
            // already-owned reward must also skip the notification.
            body.replaceInstruction(i, op(0x4f, abc.constants.getPublicQnameId("granted", true), 4));
            body.insertAll(i, Arrays.asList(
                op(0x63, value), op(0x2a), op(0x66, property), op(0x63, before),
                op(0x2a), op(0x62, value), op(0x61, property), // keep recipient below setproperty
                op(0x60, abc.constants.getPublicQnameId("AccessBridge", true)), op(0x2b), // swap
                op(0x2c, abc.constants.getStringId(source, true)),
                op(0x2c, abc.constants.getStringId(field, true)), op(0x62, before)));
        }
        if (quantities != 0 || ownership != 0)
            throw new IllegalStateException("Unexpected inventory writes in " + owner + "." + method);
        body.max_stack += 5;
        body.setModified();
    }

    private static void hookLocalOptions(ABC abc) {
        MethodBody body = abc.findBodyByClassAndName("Main", "handleGlobalErrors");
        if (body == null) throw new IllegalStateException("Missing wrapper fallback");
        List<AVM2Instruction> code = body.getCode().code;
        int site = -1;
        for (int i = 1; i < code.size(); i++) {
            AVM2Instruction ins = code.get(i);
            if (!ins.definition.instructionName.equals("setproperty")) continue;
            int name = abc.constants.getMultiname(ins.operands[0]).name_index;
            if (!"enableSols".equals(abc.constants.getString(name))) continue;
            if (site != -1 || !code.get(i - 1).definition.instructionName.equals("pushtrue"))
                throw new IllegalStateException("Unexpected wrapper fallback");
            site = i + 1;
        }
        if (site == -1) throw new IllegalStateException("Missing local save switch");
        body.insertAll(site, Arrays.asList(
            op(0x60, abc.constants.getPublicQnameId("AccessBridge", true)),
            op(0x60, abc.constants.getPublicQnameId("Options", true)),
            op(0x4f, abc.constants.getPublicQnameId("restoreOptions", true), 1)));
        body.max_stack += 2;
        body.setModified();
    }

    // Override only the movement, footstep and path cost checks. Story and
    // inventory code must always see the real number of spiked boots.
    private static void hookIce(ABC abc, String owner, String method, int expected) {
        MethodBody body = abc.findBodyByClassAndName(owner, method);
        if (body == null) throw new IllegalStateException("Missing " + owner + "." + method);
        List<AVM2Instruction> code = body.getCode().code;
        for (int i = code.size() - 2; i >= 0; --i) {
            if (!reads(abc, code.get(i), "spikedboots") || !reads(abc, code.get(i + 1), "quantity")) continue;
            body.insertAll(i + 2, Arrays.asList(
                op(0x60, abc.constants.getPublicQnameId("AccessBridge", true)),
                op(0x2b), // swap receiver below quantity
                op(0x46, abc.constants.getPublicQnameId("iceGrip", true), 1)));
            --expected;
        }
        if (expected != 0) throw new IllegalStateException("Unexpected ice checks in " + owner + "." + method);
        body.max_stack++;
        body.setModified();
    }

    private static boolean reads(ABC abc, AVM2Instruction ins, String field) {
        return ins.definition.instructionName.equals("getproperty") &&
            field.equals(abc.constants.getString(abc.constants.getMultiname(ins.operands[0]).name_index));
    }

    // Filter only the four booster comparisons. Leave the grid intact for
    // cursor labels, pathfinding, puzzle triggers and water rapids.
    private static void hookConveyors(ABC abc) {
        MethodBody body = abc.findBodyByClassAndName("MapPlayer", "updatePosition");
        List<AVM2Instruction> code = body.getCode().code;
        int expected = 53;
        for (int i = code.size() - 2; i > 0; --i) {
            AVM2Instruction ins = code.get(i);
            if (!ins.definition.instructionName.equals("pushbyte") ||
                ins.operands[0] < 50 || ins.operands[0] > 53 ||
                !code.get(i + 1).definition.instructionName.equals("equals") ||
                !code.get(i - 1).definition.instructionName.equals("getproperty")) continue;
            if (ins.operands[0] != expected--) throw new IllegalStateException("Unexpected conveyor order");
            body.insertAll(i, Arrays.asList(
                op(0x60, abc.constants.getPublicQnameId("AccessBridge", true)),
                op(0x2b), // swap receiver below grid value
                op(0xd0), // player
                op(0x46, abc.constants.getPublicQnameId("conveyorTile", true), 2)));
        }
        if (expected != 49) throw new IllegalStateException("Missing conveyor checks");
        body.max_stack += 2;
        body.setModified();
    }

    private static void hookGame(ABC abc) {
        hookIce(abc, "MapPlayer", "updatePosition", 2);
        hookConveyors(abc);
        hookIce(abc, "Maps", "findPath", 1);
        hookLocalOptions(abc);
        hookMedalUnlock(abc);
        hookGearCast(abc, "autoSpell");
        hookGearCast(abc, "bonusSpell");
        hookGrants(abc, "Player1", "stealItem", "steal", 1, 0);
        hookGrants(abc, "Battle", "addDrops", "drop", 1, 0);
        hookGrants(abc, "MapMenu", "showTreasure", "treasure", 2, 2);
        hook(abc, "Battle", "runBattle", 0, "advance");
        hook(abc, "Battle", "nextWave", 0, "wave");
        hook(abc, "Battle", "winBattle", 0, "victory");
        hook(abc, "Battle", "gameover", 0, "gameOver");
        hook(abc, "Battle", "teardown", 0, "end");
        hook(abc, "BattleMenu", "startTurn", 0, "turn");
        hook(abc, "BattleMenu", "selectTarget", 3, "select");
        hook(abc, "Player", "useSkill", 2, "skill");
        hook(abc, "Player", "useItem", 1, "item");
        hook(abc, "Foe", "makeFoe", 5, "reinforcement");
        hook(abc, "TargetMC", "animate", 1, "animation");
        hook(abc, "TargetMC", "makeMagic", 6, "magic");
        hook(abc, "Foe", "castSpell", 1, "cast");
        hook(abc, "Target", "sendHit", 1, "sendHit");
        hook(abc, "Target", "takeHit", 1, "hit");
        hook(abc, "Target", "takeHeal", 3, "heal");
        hook(abc, "DamageNumber", "displayDamage", 3, "display");
        hook(abc, "DamageNumber", "displayStatus", 2, "status");
        hook(abc, "DamageNumber", "displayBuff", 3, "buff");
    }

    public static void main(String[] args) throws Exception {
        Path path = Paths.get(args[0]);
        ABC abc = new ABC(new ABCInputStream(new MemoryInputStream(Files.readAllBytes(path))), null, null);
        if ("shop".equals(args[1])) hookGrants(abc, "shopMenu", "buyItem", "shop", 1, 1);
        else hookGame(abc);
        try (OutputStream out = Files.newOutputStream(path)) {
            abc.saveToStream(out);
        }
    }
}
