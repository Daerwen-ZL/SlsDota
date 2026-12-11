using BaseLib.Abstracts;
using SlardarMod.SlardarModCode.Extensions;
using Godot;

namespace SlardarMod.SlardarModCode.Character;

public class SlardarModPotionPool : CustomPotionPoolModel
{
    public override Color LabOutlineColor => SlardarMod.Color;
    

    public override string BigEnergyIconPath => "charui/big_energy.png".ImagePath();
    public override string TextEnergyIconPath => "charui/text_energy.png".ImagePath();
}