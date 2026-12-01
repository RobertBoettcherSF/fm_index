--  Differential check of FM_Index.Get_Rows against a brute-force substring count.
--  Fixed seed (12345); text and patterns are random.
with Ada.Text_IO; use Ada.Text_IO;
with FM_Index;    use FM_Index;
with Ada.Command_Line;

procedure Check_FM_Index is
   Seed : constant := 12345;

   --  Deterministic 64-bit LCG (Knuth MMIX constants)
   type U64 is mod 2**64;
   State : U64 := U64 (Seed);
   function Rand (N : Positive) return Natural is
   begin
      State := State * 6364136223846793005 + 1442695040888963407;
      return Natural ((State / 2**33) mod U64 (N));
   end Rand;

   Fails, Cases, Hash_Fails : Natural := 0;
begin
   Put_Line ("seed" & Long_Long_Integer'Image (Seed));
   for Iter in 1 .. 3000 loop
      declare
         L : constant Positive := 1 + Rand (25);
         N : constant Positive := L + 1;
         T : array (1 .. N) of Text_Character;
         SA : array (1 .. N) of Positive;
         BWT : array (1 .. N) of Text_Character;
         C : C_Array := [others => 0];
         Occ : Occ_Array := [others => [others => 0]];

         function Less (A, B : Positive) return Boolean is
            I : Positive := A; J : Positive := B;
         begin
            while I <= N and J <= N loop
               if T (I) /= T (J) then return T (I) < T (J); end if;
               I := I + 1; J := J + 1;
            end loop;
            return I > N;  --  shorter suffix first (cannot occur: '#' is unique)
         end Less;
      begin
         for I in 1 .. L loop
            T (I) := Text_Character'Val (Rand (4));
         end loop;
         T (N) := '#';
         for I in SA'Range loop SA (I) := I; end loop;
         for I in 2 .. N loop   --  insertion sort
            declare X : constant Positive := SA (I); J : Integer := I - 1;
            begin
               while J >= 1 and then Less (X, SA (J)) loop
                  SA (J + 1) := SA (J); J := J - 1;
               end loop;
               SA (J + 1) := X;
            end;
         end loop;
         for I in 1 .. N loop
            BWT (I) := (if SA (I) = 1 then T (N) else T (SA (I) - 1));
         end loop;
         for Ch in Text_Character loop
            declare K : Natural := 0;
            begin
               for I in 1 .. N loop if T (I) < Ch then K := K + 1; end if; end loop;
               C (Ch) := Index_Range (K);
               for Pos in 0 .. Max_Text_Size loop
                  if Pos > 0 and then Pos <= N and then BWT (Pos) = Ch then
                     Occ (Ch, Index_Range (Pos)) := Occ (Ch, Index_Range (Pos - 1)) + 1;
                  elsif Pos > 0 then
                     Occ (Ch, Index_Range (Pos)) := Occ (Ch, Index_Range (Pos - 1));
                  end if;
               end loop;
            end;
         end loop;

         for P in 1 .. 8 loop
            declare
               PL : constant Positive := 1 + Rand (4);
               Pat : Pattern_String (1 .. PL);
               Expect : Natural := 0;
               R : Search_Result;
               With_Hash : constant Boolean := Rand (5) = 0;
            begin
               for I in 1 .. PL loop Pat (I) := Text_Character'Val (Rand (4)); end loop;
               if With_Hash then Pat (PL) := '#'; end if;
               for S in 1 .. N - PL + 1 loop
                  if (for all K in 1 .. PL => T (S + K - 1) = Pat (K)) then Expect := Expect + 1; end if;
               end loop;
               R := Get_Rows (Pat, C, Occ);
               Cases := Cases + 1;
               declare Got : constant Natural := (if R.Found then Natural (R.Last) - Natural (R.First) + 1 else 0);
               begin
                  if Got /= Expect then
                     Fails := Fails + 1;
                     if With_Hash then Hash_Fails := Hash_Fails + 1; end if;
                     if Fails <= 5 then
                        Put_Line ("MISMATCH text len" & Natural'Image (L) & " pattern len" & Natural'Image (PL)
                                  & " hash=" & Boolean'Image (With_Hash)
                                  & " expected" & Natural'Image (Expect) & " got" & Natural'Image (Got));
                     end if;
                  end if;
               end;
            end;
         end loop;
      end;
   end loop;
   Put_Line ("cases" & Natural'Image (Cases) & " mismatches" & Natural'Image (Fails)
             & " (with '#' in pattern:" & Natural'Image (Hash_Fails) & ")");
   if Fails > 0 then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Check_FM_Index;
