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

    public static void main(String[] args) throws Exception {
        Path path = Paths.get(args[0]);
        ABC abc = new ABC(new ABCInputStream(new MemoryInputStream(Files.readAllBytes(path))), null, null);
        hookMedalUnlock(abc);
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
        try (OutputStream out = Files.newOutputStream(path)) {
            abc.saveToStream(out);
        }
    }
}
