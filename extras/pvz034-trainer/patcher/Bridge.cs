using Godot;

// Copied into the private runtime assembly. No save writes, background threads,
// or dependency on this build tool. -1 delegates to the game's original rule.
internal static class Bridge
{
    public static int Availability(string key)
    {
        if (Engine.GetMainLoop() is not SceneTree tree) return -1;
        var trainer = tree.Root.GetNodeOrNull<Node>("PVZ034Trainer");
        if (trainer == null) return -1;
        var result = trainer.Call("packet_unlock_override", key);
        return result.VariantType == Variant.Type.Int ? result.AsInt32() : -1;
    }
}
