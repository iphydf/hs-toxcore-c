{-# LANGUAGE CApiFFI #-}
-- | Raw bindings to @tox_machine.h@. "Network.Tox.C" is the safe API.
module FFI.Tox.Machine where

import           Data.Word       (Word16, Word32, Word64, Word8)
import           FFI.Tox.Types   (CErrNew, MachineCloseCb, MachineOpenCb,
                                  MachinePtr, MachineRandomCb, MachineSendCb,
                                  MachineWriteCb, OptionsPtr, ToxPtr)
import           Foreign.C.Types (CBool (..))
import           Foreign.Ptr     (FunPtr, Ptr)

foreign import capi "tox/tox_machine.h tox_machine_ip_size" tox_machine_ip_size
    :: Word32
foreign import capi "tox/tox_machine.h tox_machine_new" tox_machine_new
    :: OptionsPtr
    -> Word64
    -> FunPtr MachineRandomCb
    -> FunPtr MachineSendCb
    -> FunPtr MachineOpenCb
    -> FunPtr MachineWriteCb
    -> FunPtr MachineCloseCb
    -> Ptr ()
    -> Ptr CErrNew
    -> IO MachinePtr
foreign import capi "tox/tox_machine.h tox_machine_kill" tox_machine_kill
    :: MachinePtr -> IO ()
foreign import capi "tox/tox_machine.h tox_machine_get_tox" tox_machine_get_tox
    :: MachinePtr -> IO ToxPtr
foreign import capi "tox/tox_machine.h tox_machine_set_time" tox_machine_set_time
    :: MachinePtr -> Word64 -> IO ()
foreign import capi "tox/tox_machine.h tox_machine_receive" tox_machine_receive
    :: MachinePtr -> Ptr Word8 -> Word16 -> Ptr Word8 -> Word32 -> IO CBool
foreign import capi "tox/tox_machine.h tox_machine_accept" tox_machine_accept
    :: MachinePtr -> IO Word32
foreign import capi "tox/tox_machine.h tox_machine_read" tox_machine_read
    :: MachinePtr -> Word32 -> Ptr Word8 -> Word32 -> IO CBool
foreign import capi "tox/tox_machine.h tox_machine_closed" tox_machine_closed
    :: MachinePtr -> Word32 -> IO ()
