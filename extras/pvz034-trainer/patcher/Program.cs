using Mono.Cecil;
using Mono.Cecil.Cil;
using System.Security.Cryptography;

if (args.Length != 2) throw new ArgumentException("original.dll output.dll");
const string expected = "6ce204d5f8b8a8a67f3762c5500a5fd51810eccd8f6646f9462741c14164fddb";
if (Convert.ToHexString(SHA256.HashData(File.ReadAllBytes(args[0]))).ToLowerInvariant() != expected)
    throw new InvalidDataException("Only the verified 0.34 assembly is supported.");
var resolver = new DefaultAssemblyResolver();
resolver.AddSearchDirectory(Path.GetDirectoryName(Path.GetFullPath(args[0]))!);
resolver.AddSearchDirectory(Path.GetDirectoryName(typeof(object).Assembly.Location)!);
var reader = new ReaderParameters { AssemblyResolver = resolver };
using var game = ModuleDefinition.ReadModule(args[0], reader);
using var self = ModuleDefinition.ReadModule(typeof(Bridge).Assembly.Location, reader);
var template = self.Types.Single(t => t.Name == "Bridge").Methods.Single(m => m.Name == "Availability");
var config = game.Types.Single(t => t.Name == "TowerDefensePacketConfig");
var hook = new MethodDefinition("TrainerAvailability", MethodAttributes.Private | MethodAttributes.Static,
    game.TypeSystem.Int32);
hook.Parameters.Add(new ParameterDefinition("key", ParameterAttributes.None, game.TypeSystem.String));
config.Methods.Add(hook);
hook.Body = template.Body;
foreach (var v in hook.Body.Variables) v.VariableType = game.ImportReference(v.VariableType);
foreach (var i in hook.Body.Instructions)
{
    if (i.Operand is MethodReference m) i.Operand = game.ImportReference(m);
    else if (i.Operand is FieldReference f) i.Operand = game.ImportReference(f);
    else if (i.Operand is TypeReference t) i.Operand = game.ImportReference(t);
    else if (i.Operand is ParameterDefinition p) i.Operand = hook.Parameters[p.Index];
}
foreach (var h in hook.Body.ExceptionHandlers)
    if (h.CatchType != null) h.CatchType = game.ImportReference(h.CatchType);
var unlock = config.Methods.Single(m => m.Name == "Unlock");
var first = unlock.Body.Instructions[0];
var il = unlock.Body.GetILProcessor();
var fallback = Instruction.Create(OpCodes.Pop);
var prefix = new[] {
    Instruction.Create(OpCodes.Ldarg_0),
    Instruction.Create(OpCodes.Ldfld, config.Fields.Single(f => f.Name == "saveKey")),
    Instruction.Create(OpCodes.Call, hook),
    Instruction.Create(OpCodes.Dup),
    Instruction.Create(OpCodes.Ldc_I4_0),
    Instruction.Create(OpCodes.Blt, fallback),
    Instruction.Create(OpCodes.Ldc_I4_0),
    Instruction.Create(OpCodes.Cgt),
    Instruction.Create(OpCodes.Ret), fallback
};
foreach (var i in prefix) il.InsertBefore(first, i);
game.Write(args[1]);
using var check = ModuleDefinition.ReadModule(args[1]);
if (check.AssemblyReferences.Any(r => r.Name == "Patcher")) throw new Exception("Build dependency leaked into game.");
Console.WriteLine("Patched private runtime only: one availability hook; original file untouched.");
