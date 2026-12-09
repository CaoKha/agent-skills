------------------------------ MODULE Claim ------------------------------
CONSTANTS Workers, Atomic
VARIABLES owner, sawFree, claimed

Init == /\ owner = 0
        /\ sawFree = {}
        /\ claimed = {}

\* Compare-and-set the owner and return success only if the job was free.
ClaimAtomic(w) == /\ owner = 0
                  /\ owner' = w
                  /\ claimed' = claimed \cup {w}
                  /\ UNCHANGED sawFree

\* Read the owner and remember that the job was free.
ReadFree(w) == /\ owner = 0
               /\ w \notin sawFree
               /\ sawFree' = sawFree \cup {w}
               /\ UNCHANGED <<owner, claimed>>

\* Write the owner and return success using the earlier read.
WriteOwner(w) == /\ w \in sawFree
                 /\ owner' = w
                 /\ claimed' = claimed \cup {w}
                 /\ sawFree' = sawFree \ {w}

Next == \E w \in Workers:
          IF Atomic THEN ClaimAtomic(w) ELSE ReadFree(w) \/ WriteOwner(w)

TypeOK == /\ owner \in Workers \cup {0}
          /\ sawFree \subseteq Workers
          /\ claimed \subseteq Workers
AtMostOneOwner == \A w, v \in claimed : w = v
=========================================================================
