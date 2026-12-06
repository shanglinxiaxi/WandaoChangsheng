using System;

namespace Wandao.Domain;

/// <summary>
/// Enum helpers for the .NET Standard 2.1 API surface.
/// </summary>
internal static class EnumCompatibility
{
    public static T[] GetValues<T>() where T : struct, Enum =>
        (T[])Enum.GetValues(typeof(T));

    public static bool IsDefined<T>(T value) where T : struct, Enum =>
        Enum.IsDefined(typeof(T), value);
}
