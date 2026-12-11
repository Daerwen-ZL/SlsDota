using BaseLib.Abstracts;
using BaseLib.Extensions;
using BaseLib.Utils;
using SlardarMod.SlardarModCode.Character;
using SlardarMod.SlardarModCode.Extensions;

namespace SlardarMod.SlardarModCode.Potions;

[Pool(typeof(SlardarModPotionPool))]
public abstract class SlardarModPotion : CustomPotionModel
{
	public override string? CustomPackedImagePath =>
		$"{Id.Entry.RemovePrefix().ToLowerInvariant()}.png".PotionImagePath();
	public override string? CustomPackedOutlinePath =>
		$"{Id.Entry.RemovePrefix().ToLowerInvariant()}.png".PotionOutlineImagePath();
}