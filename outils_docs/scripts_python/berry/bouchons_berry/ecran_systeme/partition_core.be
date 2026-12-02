# Bouchon de partition_core pour banc_ecran_systeme : has_factory() rend global.FABRIQUE (partition safeboot) ;
# global.LECTURES_PARTITION compte les lectures de la table (une seule attendue par demarrage)
var partition_core = module("partition_core")
class Partition
    def init()    import global    global.LECTURES_PARTITION = (global.LECTURES_PARTITION == nil ? 0 : global.LECTURES_PARTITION) + 1    end
    def has_factory()    import global    return global.FABRIQUE == true    end
end
partition_core.Partition = Partition
return partition_core
