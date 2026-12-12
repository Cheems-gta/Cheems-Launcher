HMCLCore · Android launch arguments
==================================

Modified for Cheems from the [HMCL Authors' source at ae3098e](https://github.com/HMCL-dev/HMCL/tree/ae3098e905c9f2969e9154a0466a5837c46dd33a/HMCLCore/src/main/java/org/jackhuang/hmcl/game).
See LICENSE including both additional terms. Cheems is an independent modification.

The Android host uses HMCL's argument expansion, feature rules and ordered list parsing. Gson adapters, desktop OS checks and desktop JVM defaults are excluded. Cheems checks the signed-in session and Mojang metadata, selects the supported templates and hands them to this subset. This is not a distribution of the full desktop launcher.
