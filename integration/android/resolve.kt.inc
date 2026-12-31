                            "resolveForLaunch" -> {
                                val loader = requireNotNull(call.argument<String>("loader"))
                                val revision = requireNotNull(call.argument<String>("revision"))
                                require(loader.isEmpty() || loader in CheemsMods.loaders)
                                require(if (loader.isEmpty()) revision.isEmpty() else validVersionId(revision))
                                withContext(Dispatchers.IO) { repo.refreshVersions() }
                                val id = if (loader.isEmpty()) {
                                    if (!withContext(Dispatchers.IO) { repo.hasVersion(version) && isGameReady(repo, version) }) {
                                        installVersion(profile, version, integrityCheck = true)
                                    }
                                    version
                                } else ensureLoader(profile, version, loader, revision, null, repair = false)
                                withContext(Dispatchers.IO) {
                                    check(repo.hasVersion(id) && !Files.exists(pendingComponents(repo, id)))
                                    win.cheems.independent.InstanceRoute.bind(filesDir, id, version, loader)
                                }
                                profile.selectedVersion = id
                                reply.success(id)
                            }
