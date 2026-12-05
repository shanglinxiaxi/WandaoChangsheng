// Unity 6 uses the .NET Standard 2.1 API profile. This compiler support type
// allows SDK-built record metadata to target that profile without .NET 5+ BCL APIs.
#if NETSTANDARD2_1
namespace System.Runtime.CompilerServices
{
    internal static class IsExternalInit { }
}
#endif
